import { productionGuard } from "../_shared/production_guard.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { createPersonAliases, ownerTopics } from "../_shared/ai_privacy.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const reply = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { ...cors, "Content-Type": "application/json" },
});

Deno.serve(productionGuard("owner-assistant", async (request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (request.method !== "POST") return reply({ error: "Method not allowed" }, 405);

  const url = Deno.env.get("SUPABASE_URL");
  const anon = Deno.env.get("SUPABASE_ANON_KEY");
  const aiKey = Deno.env.get("GROQ_API_KEY");
  const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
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
    .select("role").eq("id", authData.user.id).single();
  if (profileError || profile?.role !== "owner") {
    return reply({ error: "Owner access required" }, 403);
  }

  const maxBytes = 16 * 1024;
  if (Number(request.headers.get('content-length') || 0) > maxBytes) return reply({ error: 'Request too large' }, 413);
  let body: { message?: string } = {};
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
  const message = typeof body.message === "string" ? body.message.trim() : "";
  if (!message || message.length > 1200) return reply({ error: "Message must be 1–1200 characters" }, 400);

  const salonDay = new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Istanbul" }).format(new Date());
  const start = new Date(`${salonDay}T00:00:00+03:00`);
  const end = new Date(start.getTime() + 24 * 60 * 60 * 1000);
  const startIso = start.toISOString();
  const endIso = end.toISOString();
  const membershipNow = new Date().toISOString();

  const [classesResult, shiftsResult, availabilityResult, appointmentsResult, checkinsResult, membersResult, occupancyResult] = await Promise.all([
    userClient.from("group_classes")
      .select("id,title,starts_at,ends_at,capacity,instructor:profiles!group_classes_instructor_id_fkey(full_name)")
      .eq("active", true).gte("starts_at", startIso).lt("starts_at", endIso)
      .order("starts_at").limit(80),
    userClient.from("staff_shifts")
      .select("staff_id,starts_at,ends_at,staff:profiles!staff_shifts_staff_id_fkey(full_name,role)")
      .lt("starts_at", endIso).gt("ends_at", startIso).limit(200),
    userClient.from("staff_availability")
      .select("staff_id,weekday,starts_at,ends_at,staff:profiles!staff_availability_staff_id_fkey(full_name,role)")
      .eq("active", true).limit(200),
    userClient.from("pt_appointments")
      .select("status,starts_at,ends_at,pt:profiles!pt_appointments_pt_id_fkey(full_name)")
      .gte("starts_at", startIso).lt("starts_at", endIso).limit(200),
    userClient.from("checkins")
      .select("id", { count: "exact", head: true })
      .is("checked_out_at", null),
    userClient.from("memberships")
      .select("member_id")
      .eq("status", "active").lte("starts_at", membershipNow).gt("ends_at", membershipNow).limit(10000),
    userClient.rpc("get_gym_occupancy"),
  ]);

  const errors = [classesResult, shiftsResult, availabilityResult, appointmentsResult, checkinsResult, membersResult]
    .filter((result) => result.error);
  if (errors.length) return reply({ error: "Operational data could not be loaded securely." }, 503);

  const classes = classesResult.data ?? [];
  const bookingsResult = classes.length
    ? await userClient.from("class_bookings").select("class_id,status")
        .in("class_id", classes.map((row) => row.id)).limit(1000)
    : { data: [], error: null };
  if (bookingsResult.error) return reply({ error: "Class attendance data could not be loaded." }, 503);

  const bookingRows = bookingsResult.data ?? [];
  const alias = createPersonAliases();
  const classSummaries = classes.map((row, index) => {
    const bookings = bookingRows.filter((booking) => booking.class_id === row.id);
    return {
      title: 'Ders ' + (index + 1),
      instructor: alias((row.instructor as { full_name?: string } | null)?.full_name),
      starts_at: row.starts_at,
      ends_at: row.ends_at,
      capacity: row.capacity,
      booked: bookings.filter((booking) => booking.status === "booked").length,
      attended: bookings.filter((booking) => booking.status === "attended").length,
      no_show: bookings.filter((booking) => booking.status === "no_show").length,
      cancelled: bookings.filter((booking) => booking.status === "cancelled").length,
    };
  });

  const appointments = appointmentsResult.data ?? [];
  const operationsContext = {
    date: start.toLocaleDateString("tr-TR", { timeZone: "Europe/Istanbul" }),
    active_memberships: membersResult.data?.length ?? 0,
    current_gym_occupancy_percent: occupancyResult.error ? null : occupancyResult.data,
    members_currently_inside: checkinsResult.count ?? 0,
    staff_on_shift_today: (shiftsResult.data ?? []).map((row) => ({
      name: alias((row.staff as { full_name?: string } | null)?.full_name),
      role: (row.staff as { role?: string } | null)?.role ?? "unknown",
      starts_at: row.starts_at,
      ends_at: row.ends_at,
    })),
    staff_with_published_availability: (availabilityResult.data ?? []).map((row) => ({
      name: alias((row.staff as { full_name?: string } | null)?.full_name),
      role: (row.staff as { role?: string } | null)?.role ?? "unknown",
      weekday: row.weekday,
      starts_at: row.starts_at,
      ends_at: row.ends_at,
    })),
    classes_today: classSummaries,
    pt_appointments_today: {
      total: appointments.length,
      assigned_pt_aliases: [...new Set(appointments.map((row) => alias((row.pt as { full_name?: string } | null)?.full_name)))],
      pending: appointments.filter((row) => row.status === "pending").length,
      confirmed: appointments.filter((row) => row.status === "confirmed").length,
      completed: appointments.filter((row) => row.status === "completed").length,
      cancelled: appointments.filter((row) => row.status === "cancelled").length,
    },
  };


  let providerStage = "request";
  try {
    const response = await fetch("https://api.groq.com/openai/v1/chat/completions", {
      signal: AbortSignal.timeout(20000),
      method: "POST",
      headers: { Authorization: "Bearer " + aiKey, "Content-Type": "application/json" },
      body: JSON.stringify({
        model: Deno.env.get("GROQ_MODEL") ?? "openai/gpt-oss-20b",
        temperature: 0.2,
        max_tokens: 650,
        messages: [
          {
            role: "system",
            content: [
              "You are the H2HFITNESS owner operations assistant.",
              "Answer in Turkish unless the user writes in another language.",
              "Help the owner understand today's class schedule, class capacity, attendance, no-shows, cancellations, PT appointments, staff shift coverage, published availability, active memberships, and gym occupancy.",
              "Use only the operational aggregate context supplied with the question. Do not invent missing data or claim access to finance, revenue, payment, health forms, medical records, or individual member profiles.",
              "Staff and classes are represented by per-request aliases. Do not infer identities, request private information or claim to know names. The supplied topics are locally selected, not the original owner question.",
              "When a value is null or a dataset is empty, say it is unavailable rather than guessing.",
              "Do not execute or claim to execute operational changes. You only explain and summarize; the owner must use the relevant management screen to make changes.",
              "Be concise, practical, and age-appropriate."
            ].join(" "),
          },
          { role: "user", content: "Requested operational topics:\n" + ownerTopics(message) + "\n\nToday's operational summary (aggregated, no member identifiers):\n" + JSON.stringify(operationsContext) },
        ],
      }),
    });
    providerStage = "decode";
    if (!response.ok) {
      const payload = await response.json().catch(() => null);
      const upstreamCode = payload?.error?.code;
      const acceptedCodes = [
        "invalid_api_key", "model_not_found", "model_decommissioned",
        "rate_limit_exceeded", "context_length_exceeded", "insufficient_quota",
      ];
      const code = acceptedCodes.includes(upstreamCode) ? upstreamCode : "unknown";
      console.warn(`owner-assistant Groq rejected: HTTP ${response.status}, code ${code}`);
      return reply({ error: "AI provider request failed" }, 502);
    }
    const payload = await response.json();
    const choice = payload?.choices?.[0];
    const answer = typeof choice?.message?.content === "string"
      ? choice.message.content.trim()
      : "";
    if (!answer) {
      const reason = ["length", "content_filter", "stop", "tool_calls"].includes(choice?.finish_reason)
        ? choice.finish_reason : "unknown";
      console.warn(`owner-assistant Groq empty answer: finish_reason ${reason}`);
      return reply({ error: "Empty AI response" }, 502);
    }
    return reply({ answer, disclaimer: "Yapay zekâ yalnızca operasyon verilerini özetler; değişiklikleri yönetim ekranından sen onaylamalısın." });
  } catch {
    console.warn(`owner-assistant Groq failed while processing stage: ${providerStage}`);
    return reply({ error: "Assistant request failed" }, 502);
  }
}));
