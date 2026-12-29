import { productionGuard } from "../_shared/production_guard.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { redactPersonalText } from "../_shared/ai_privacy.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const reply = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { ...cors, "Content-Type": "application/json" },
});

Deno.serve(productionGuard("meal-analysis", async (request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (request.method !== "POST") return reply({ error: "Method not allowed" }, 405);
  const url = Deno.env.get("SUPABASE_URL");
  const anon = Deno.env.get("SUPABASE_ANON_KEY");
  const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const aiKey = Deno.env.get("GROQ_API_KEY");
  if (!url || !anon || !service) return reply({ error: "Server configuration missing" }, 500);
  if (!aiKey) return reply({ error: "Free AI provider is not configured" }, 503);
  const authorization = request.headers.get("Authorization");
  if (!authorization) return reply({ error: "Authentication required" }, 401);
  const userClient = createClient(url, anon, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false },
  });
  const { data: authData, error: authError } = await userClient.auth.getUser();
  if (authError || !authData.user) return reply({ error: "Invalid session" }, 401);

  // Reserve before any expensive profile, consent or operational queries.
  const budgetClient = createClient(url, service, { auth: { persistSession: false } });
  const { data: reserved, error: budgetError } = await budgetClient.rpc("reserve_ai_request", { actor_id: authData.user.id });
  if (budgetError) return reply({ error: "AI service temporarily unavailable" }, 503);
  if (reserved !== true) return reply({ error: "AI usage limit reached" }, 429);

  const permission = await userClient.from("ai_transfer_permissions").select("accepted").eq("user_id",authData.user.id).eq("notice_version","v1").maybeSingle();
  if (permission.error || permission.data?.accepted !== true) return reply({error:"AI kullanım izni gerekli"},403);
  if (Deno.env.get("AI_TRANSFER_APPROVED") !== "true") return reply({error:"AI özelliği şu anda kapalı"},403);
  const { data: profile, error: profileError } = await userClient.from("profiles")
    .select("role,full_name").eq("id", authData.user.id).single();
  if (profileError || profile?.role !== "member") return reply({ error: "Member access required" }, 403);
  const ageReview = await userClient.rpc("my_age_review_status");
  if (ageReview.error || ageReview.data !== "adult_review_recorded") return reply({ error: "Verified adult eligibility required" }, 403);
  const consent = await userClient.rpc("has_current_health_consent",{target_member:authData.user.id});
  if (consent.error || consent.data !== true) return reply({error:"Current consent required"},403);
  const salonDay = new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Istanbul" }).format(new Date());
  const { data: ptAssignment, error: ptAssignmentError } = await userClient.from("pt_assignments")
    .select("id").eq("member_id", authData.user.id).eq("staff_role", "pt")
    .eq("active", true).lte("starts_on", salonDay).or(`ends_on.is.null,ends_on.gte.${salonDay}`).limit(1).maybeSingle();
  if (ptAssignmentError || !ptAssignment) {
    return reply({ error: "AI nutrition estimates are available only to members with an active PT assignment." }, 403);
  }
  const membershipNow = new Date().toISOString();
  const { data: activeMembership, error: membershipError } = await userClient.from("memberships")
    .select("id").eq("member_id", authData.user.id).eq("status", "active")
    .lte("starts_at", membershipNow).gt("ends_at", membershipNow).limit(1).maybeSingle();
  if (membershipError || !activeMembership) {
    return reply({ error: "An active membership is required to use AI features." }, 403);
  }

  const maxBytes = 16 * 1024;
  if (Number(request.headers.get('content-length') || 0) > maxBytes) return reply({ error: 'Request too large' }, 413);
  let body: { meal_id?: string } = {};
  try {
    const reader = request.body?.getReader();
    if (!reader) return reply({ error: "Invalid JSON" }, 400);
    let size = 0; const decoder = new TextDecoder(); let raw = "";
    while (true) {
      const part = await reader.read();
      if (part.done) break;
      size += part.value.byteLength;
      if (size > maxBytes) { await reader.cancel(); return reply({ error: "Request too large" }, 413); }
      raw += decoder.decode(part.value, { stream: true });
    }
    body = JSON.parse(raw + decoder.decode());
    if (!body || typeof body !== "object" || Array.isArray(body)) return reply({ error: "Invalid JSON" }, 400);
  } catch { return reply({ error: "Invalid JSON" }, 400); }
  if (!body.meal_id || !/^[0-9a-f-]{36}$/i.test(body.meal_id)) return reply({ error: "Valid meal_id required" }, 400);
  const { data: meal, error: mealError } = await userClient.from("meals")
    .select("id,meal_type,description").eq("id", body.meal_id).eq("member_id",authData.user.id).single();
  if (mealError || !meal) return reply({ error: "Meal not found" }, 404);
  const prompt = [
    "Estimate nutrition for the described meal. Return ONLY JSON with numeric calories, protein_g, carbs_g, fat_g and short ai_comment.",
    "Use estimates and be transparent about uncertainty. Do not diagnose, prescribe diets, recommend supplements, or make medical claims.",
    "If portion size is unclear, state that estimates may vary significantly.",
    "Meal type: " + redactPersonalText(String(meal.meal_type), [String(profile?.full_name ?? "")]),
    "Description: " + redactPersonalText(String(meal.description), [String(profile?.full_name ?? "")]),
  ].join("\n");
  let analysis: { calories: number; protein_g: number; carbs_g: number; fat_g: number; ai_comment: string };

  try {
    const response = await fetch("https://api.groq.com/openai/v1/chat/completions", {
      signal: AbortSignal.timeout(20000),
      method: "POST",
      headers: { "Authorization": "Bearer " + aiKey, "Content-Type": "application/json" },
      body: JSON.stringify({
        model: Deno.env.get("GROQ_MODEL") ?? "openai/gpt-oss-20b",
        temperature: 0.2,
        response_format: { type: "json_object" },
        messages: [
          { role: "system", content: "You provide cautious food nutrition estimates, not medical advice." },
          { role: "user", content: prompt },
        ],
      }),
    });
    if (!response.ok) return reply({ error: "AI provider request failed" }, 502);
    const payload = await response.json();
    const parsed = JSON.parse(payload.choices?.[0]?.message?.content ?? "{}");
    const numeric = (value: unknown) => {
      const n = Number(value);
      if (!Number.isFinite(n) || n < 0 || n > 100000) throw new Error("Invalid value");
      return n;
    };
    analysis = {
      calories: numeric(parsed.calories),
      protein_g: numeric(parsed.protein_g),
      carbs_g: numeric(parsed.carbs_g),
      fat_g: numeric(parsed.fat_g),
      ai_comment: String(parsed.ai_comment ?? "Yaklaşık değerlerdir; porsiyon ve hazırlama şekline göre değişebilir.").slice(0, 600),
    };
  } catch {
    return reply({ error: "Could not analyse meal" }, 502);
  }
  const admin = createClient(url, service, { auth: { persistSession: false } });
  const { error: saveError } = await admin.from("meal_analyses").upsert(
    { meal_id: meal.id, ...analysis }, { onConflict: "meal_id" },
  );
  if (saveError) return reply({ error: "Could not save analysis" }, 500);
  return reply({ analysis, disclaimer: "Besin değerleri yaklaşık tahmindir; sağlık veya tedavi önerisi değildir." });
}));
