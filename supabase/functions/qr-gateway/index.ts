import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-door-secret",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

async function sha256(value: string): Promise<string> {
  const bytes = new TextEncoder().encode(value);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

function randomToken(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(32));
  return [...bytes].map((b) => b.toString(16).padStart(2, "0")).join("");
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (request.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const url = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !anonKey || !serviceKey) return json({ error: "Server configuration missing" }, 500);

  const admin = createClient(url, serviceKey, { auth: { persistSession: false } });
  let body: { action?: string; token?: string } = {};
  try { body = await request.json(); } catch { return json({ error: "Invalid JSON" }, 400); }

  if (body.action === "create") {
    const bearer = request.headers.get("Authorization");
    if (!bearer) return json({ error: "Authentication required" }, 401);
    const userClient = createClient(url, anonKey, {
      global: { headers: { Authorization: bearer } },
      auth: { persistSession: false },
    });
    const { data: userData, error: userError } = await userClient.auth.getUser();
    if (userError || !userData.user) return json({ error: "Invalid session" }, 401);

    const now = new Date().toISOString();
    const { data: membership, error: membershipError } = await admin
      .from("memberships").select("id")
      .eq("member_id", userData.user.id).eq("status", "active")
      .lte("starts_at", now).gt("ends_at", now).limit(1).maybeSingle();
    if (membershipError) return json({ error: "Membership check failed" }, 500);
    if (!membership) return json({ error: "Active membership required" }, 403);

    const token = randomToken();
    const expiresAt = new Date(Date.now() + 30_000).toISOString();
    const { error } = await admin.from("qr_tokens").insert({
      member_id: userData.user.id,
      token_hash: await sha256(token),
      expires_at: expiresAt,
    });
    if (error) return json({ error: "Could not create QR token" }, 500);
    return json({ token, expires_at: expiresAt });
  }

  if (body.action === "redeem") {
    const expectedSecret = Deno.env.get("DOOR_SCANNER_SECRET");
    const suppliedSecret = request.headers.get("x-door-secret");
    if (!expectedSecret || !suppliedSecret || suppliedSecret !== expectedSecret) {
      return json({ error: "Scanner authentication failed" }, 401);
    }
    if (!body.token || body.token.length !== 64) return json({ error: "Invalid token" }, 400);

    const now = new Date().toISOString();
    const { data: redeemed, error: redeemError } = await admin
      .from("qr_tokens")
      .update({ redeemed_at: now })
      .eq("token_hash", await sha256(body.token))
      .is("redeemed_at", null)
      .gt("expires_at", now)
      .select("id,member_id")
      .maybeSingle();
    if (redeemError) return json({ error: "Token validation failed" }, 500);
    if (!redeemed) return json({ error: "Token expired or already used" }, 409);

    const { data: membership, error: membershipError } = await admin
      .from("memberships").select("id")
      .eq("member_id", redeemed.member_id).eq("status", "active")
      .lte("starts_at", now).gt("ends_at", now).limit(1).maybeSingle();
    if (membershipError || !membership) return json({ error: "Active membership required" }, 403);

    const { data: checkin, error: checkinError } = await admin
      .from("checkins").insert({ member_id: redeemed.member_id })
      .select("id,checked_in_at").single();
    if (checkinError) return json({ error: "Check-in failed" }, 500);

    // The physical controller must consume this authorized result over a
    // separately secured local/network integration; this function does not
    // directly operate door hardware.
    return json({ authorized: true, checkin_id: checkin.id, checked_in_at: checkin.checked_in_at });
  }

  return json({ error: "Unknown action" }, 400);
});
