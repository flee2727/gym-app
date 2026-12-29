import { productionGuard } from "../_shared/production_guard.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { aiResponse, educationTopic, localEducation, readQuestion, requestEducation } from "../_shared/ai_gateway.ts";

const { preflight, reply } = aiResponse("general-education");

Deno.serve(productionGuard("sports-assistant", async (request) => {
  if (request.method === "OPTIONS") return preflight();
  if (request.method !== "POST") return reply({ error: "Method not allowed" }, 405);

  const url = Deno.env.get("SUPABASE_URL");
  const anon = Deno.env.get("SUPABASE_ANON_KEY");
  const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !anon || !service) return reply({ error: "Server configuration missing" }, 500);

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
  
  const { data: profile, error: profileError } = await userClient.from("profiles")
    .select("role").eq("id", authData.user.id).single();
  if (profileError || profile?.role !== "member") return reply({ error: "Member access required" }, 403);

  const ageReview = await userClient.rpc("my_age_review_status");
  if (ageReview.error || ageReview.data !== "adult_review_recorded") {
    return reply({ error: "Verified adult eligibility required" }, 403);
  }

  const salonDay = new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Istanbul" }).format(new Date());
  const { data: ptAssignment, error: ptAssignmentError } = await userClient.from("pt_assignments")
    .select("id")
    .eq("member_id", authData.user.id)
    .eq("staff_role", "pt")
    .eq("active", true)
    .lte("starts_on", salonDay)
    .or(`ends_on.is.null,ends_on.gte.${salonDay}`)
    .limit(1)
    .maybeSingle();
  if (ptAssignmentError || !ptAssignment) {
    return reply({ error: "AI assistant is available only to members with an active PT assignment." }, 403);
  }

  const membershipNow = new Date().toISOString();
  const { data: activeMembership, error: membershipError } = await userClient.from("memberships")
    .select("id")
    .eq("member_id", authData.user.id)
    .eq("status", "active")
    .lte("starts_at", membershipNow)
    .gt("ends_at", membershipNow)
    .limit(1)
    .maybeSingle();
  if (membershipError || !activeMembership) {
    return reply({ error: "An active membership is required to use the assistant." }, 403);
  }

  const question = await readQuestion(request);
  if (typeof question === "number") return reply({ error: "Invalid question" }, question);
  const topic = educationTopic(question);
  const answer = await requestEducation(topic, {
    enabled: Deno.env.get("AI_PUBLIC_EDUCATION_ENABLED"),
    key: Deno.env.get("GROQ_API_KEY"),
    model: Deno.env.get("GROQ_MODEL"),
  }) ?? localEducation(topic);
  return reply({ answer, disclaimer: "Genel bilgilendirmedir; kişisel sağlık veya tedavi önerisi değildir." });
}));
