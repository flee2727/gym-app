import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const reply = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { ...cors, "Content-Type": "application/json" },
});

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (request.method !== "POST") return reply({ error: "Method not allowed" }, 405);

  const url = Deno.env.get("SUPABASE_URL");
  const anon = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? Deno.env.get("SUPABASE_SECRET_KEY");
  if (!url || !anon || !serviceKey) return reply({ error: "Server configuration missing" }, 500);

  const authorization = request.headers.get("Authorization");
  if (!authorization) return reply({ error: "Authentication required" }, 401);

  const caller = createClient(url, anon, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: authData, error: authError } = await caller.auth.getUser();
  if (authError || !authData.user) return reply({ error: "Invalid session" }, 401);

  const { data: profile, error: profileError } = await caller.from("profiles")
    .select("role").eq("id", authData.user.id).single();
  if (profileError || profile?.role !== "owner") return reply({ error: "Salon sahibi yetkisi gerekli" }, 403);

  let body: { email?: string; full_name?: string; role?: string } = {};
  try { body = await request.json(); } catch { return reply({ error: "Invalid JSON" }, 400); }
  const email = typeof body.email === "string" ? body.email.trim().toLowerCase() : "";
  const fullName = typeof body.full_name === "string" ? body.full_name.trim() : "";
  const role = body.role;
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return reply({ error: "Geçerli bir e-posta adresi girin." }, 400);
  if (fullName.length < 2 || fullName.length > 80) return reply({ error: "Ad soyad 2–80 karakter olmalı." }, 400);
  if (!["pt", "dietitian", "reception"].includes(role ?? "")) {
    return reply({ error: "Geçersiz personel rolü." }, 400);
  }

  const admin = createClient(url, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: inviteData, error: inviteError } = await admin.auth.admin.inviteUserByEmail(email, {
    data: { full_name: fullName },
  });
  if (inviteError || !inviteData.user) {
    return reply({ error: inviteError?.message ?? "Personel daveti gönderilemedi." }, 400);
  }

  const { error: profileUpsertError } = await admin.from("profiles").upsert({
    id: inviteData.user.id,
    full_name: fullName,
    role,
  }, { onConflict: "id" });
  if (profileUpsertError) {
    // Do not leave a privileged account silently half-provisioned.
    await admin.auth.admin.deleteUser(inviteData.user.id);
    return reply({ error: "Personel profili oluşturulamadı; davet geri alındı." }, 500);
  }

  await admin.from("audit_log").insert({
    actor_id: authData.user.id,
    action: "staff_invited",
    resource_type: "profile",
    resource_id: inviteData.user.id,
    details: { role, email },
  });

  return reply({ ok: true, role, email, message: "Davet e-postası gönderildi." });
});
