import { productionGuard } from "../_shared/production_guard.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

type ServiceAccount = {
  project_id: string;
  client_email: string;
  private_key: string;
};

type OutboxRow = {
  id: string;
  recipient_id: string;
  event_type: string;
  title: string;
  body: string;
  dispatch_attempts: number;
};

type PushDevice = {
  user_id: string;
  token: string;
};

const MAX_DISPATCH_ATTEMPTS = 8;

const reply = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

const base64Url = (value: string | Uint8Array): string => {
  const bytes = typeof value === "string" ? new TextEncoder().encode(value) : value;
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
};

const pemToBytes = (pem: string): Uint8Array => {
  const body = pem.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const binary = atob(body);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes;
};

const accessToken = async (account: ServiceAccount): Promise<string> => {
  const now = Math.floor(Date.now() / 1000);
  const unsigned = `${base64Url(JSON.stringify({ alg: "RS256", typ: "JWT" }))}.${base64Url(
    JSON.stringify({
      iss: account.client_email,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: "https://oauth2.googleapis.com/token",
      iat: now,
      exp: now + 3600,
    }),
  )}`;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToBytes(account.private_key.replace(/\\n/g, "\n")),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(unsigned),
  );
  const jwt = `${unsigned}.${base64Url(new Uint8Array(signature))}`;
  const response = await fetch("https://oauth2.googleapis.com/token", {
    signal: AbortSignal.timeout(15000),
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: jwt,
    }),
  });
  if (!response.ok) throw new Error(`FCM auth failed (${response.status})`);
  const payload = await response.json();
  if (!payload.access_token) throw new Error("FCM auth token missing");
  return String(payload.access_token);
};

Deno.serve(productionGuard("push-delivery", async (request) => {
  if (request.method !== "POST") return reply({ error: "Method not allowed" }, 405);

  const workerSecret = Deno.env.get("PUSH_WORKER_SECRET");
  if (!workerSecret || request.headers.get("x-push-worker-secret") !== workerSecret) {
    return reply({ error: "Unauthorized" }, 401);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRole = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const serviceAccountJson = Deno.env.get("FCM_SERVICE_ACCOUNT_JSON");
  if (!supabaseUrl || !serviceRole || !serviceAccountJson) {
    return reply({ error: "Push delivery is not configured" }, 503);
  }

  let account: ServiceAccount;
  try {
    account = JSON.parse(serviceAccountJson);
  } catch {
    return reply({ error: "FCM_SERVICE_ACCOUNT_JSON is not valid JSON" }, 503);
  }
  if (!account.project_id || !account.client_email || !account.private_key) {
    return reply({ error: "FCM service account is incomplete" }, 503);
  }

  const client = createClient(supabaseUrl, serviceRole, {
    auth: { persistSession: false },
  });

  const { data: claimed, error: claimError } = await client.rpc("claim_due_notifications", {
    p_limit: 50,
  });
  if (claimError) return reply({ error: "Notification queue could not be claimed" }, 500);
  const rows = (claimed ?? []) as OutboxRow[];
  if (rows.length === 0) {
    return reply({ processed: 0, sent: 0, failed: 0, tokensRemoved: 0, exhausted: 0 });
  }

  const recipientIds = [...new Set(rows.map((row) => row.recipient_id))];
  const { data: deviceRows, error: deviceError } = await client
    .from("push_devices")
    .select("user_id,token")
    .in("user_id", recipientIds);

  if (deviceError) return reply({ error: "Push devices could not be read" }, 500);
  const devices = (deviceRows ?? []) as PushDevice[];

  let token: string;
  try {
    token = await accessToken(account);
  } catch {
    return reply({ error: "FCM access token could not be created" }, 502);
  }

  let sent = 0;
  let failed = 0;
  let exhausted = 0;
  const invalidTokens = new Set<string>();
  const finish = async (row: OutboxRow, update: Record<string, unknown>) => {
    await client
      .from("notification_outbox")
      .update({ claimed_at: null, ...update })
      .eq("id", row.id);
  };

  for (const row of rows) {
    const targets = devices.filter((device) => device.user_id === row.recipient_id);
    if (targets.length === 0) {
      await finish(row, { sent_at: new Date().toISOString(), last_error: null });
      continue;
    }

    let delivered = false;
    let lastError: string | null = null;
    for (const target of targets) {
      const response = await fetch(
        `https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`,
        {
          method: "POST",
          headers: {
            Authorization: `Bearer ${token}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            message: {
              token: target.token,
              notification: { title: row.title, body: row.body },
              data: {
                notification_id: row.id,
                event_type: row.event_type,
              },
              android: { priority: "high" },
              apns: {
                headers: { "apns-priority": "10" },
                payload: { aps: { sound: "default", "mutable-content": 1 } },
              },
            },
          }),
        },
      );

      if (response.ok) {
        delivered = true;
        sent++;
        continue;
      }

      failed++;
      const detail = await response.text().catch(() => "");
      if (response.status === 404 || /UNREGISTERED|INVALID_ARGUMENT/i.test(detail)) {
        invalidTokens.add(target.token);
      }
      // Never persist the token or the raw provider body.
      const code = detail.match(/"errorCode"\s*:\s*"([A-Z0-9_]{1,64})"/)?.[1] ?? "UNKNOWN";
      lastError = `FCM ${response.status} ${code}`.slice(0, 120);
    }

    // Transient FCM failures stay pending so the next worker run can retry.
    if (delivered) {
      await finish(row, { sent_at: new Date().toISOString(), last_error: null });
    } else if (row.dispatch_attempts >= MAX_DISPATCH_ATTEMPTS) {
      exhausted++;
      await finish(row, { exhausted_at: new Date().toISOString(), last_error: lastError });
    } else {
      await finish(row, { last_error: lastError });
    }
  }

  let tokensRemoved = 0;
  if (invalidTokens.size > 0) {
    const { count } = await client
      .from("push_devices")
      .delete({ count: "exact" })
      .in("token", [...invalidTokens]);
    tokensRemoved = count ?? invalidTokens.size;
  }

  return reply({ processed: rows.length, sent, failed, tokensRemoved, exhausted });
}));
