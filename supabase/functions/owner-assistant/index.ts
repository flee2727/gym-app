import { productionGuard } from "../_shared/production_guard.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { aiResponse, readQuestion } from "../_shared/ai_gateway.ts";
import { ownerTopics } from "../_shared/ai_privacy.ts";

const { preflight, reply } = aiResponse("local-operations");

Deno.serve(productionGuard("owner-assistant", async (request) => {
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
  if (profileError || profile?.role !== "owner") {
    return reply({ error: "Owner access required" }, 403);
  }

  const question = await readQuestion(request);
  if (typeof question === "number") return reply({ error: "Invalid question" }, question);
  const topics = ownerTopics(question);

  const salonDay = new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Istanbul" }).format(new Date());
  const start = new Date(`${salonDay}T00:00:00+03:00`);
  const end = new Date(start.getTime() + 24 * 60 * 60 * 1000);
  const startIso = start.toISOString();
  const endIso = end.toISOString();
  const membershipNow = new Date().toISOString();

  const [classes, shifts, availability, appointments, members, occupancy] = await Promise.all([
    userClient.from("group_classes").select("id,capacity")
      .eq("active", true).gte("starts_at", startIso).lt("starts_at", endIso).limit(80),
    userClient.from("staff_shifts").select("staff_id", { count: "exact", head: true })
      .lt("starts_at", endIso).gt("ends_at", startIso),
    userClient.from("staff_availability").select("staff_id", { count: "exact", head: true })
      .eq("active", true),
    userClient.from("pt_appointments").select("status")
      .gte("starts_at", startIso).lt("starts_at", endIso).limit(200),
    userClient.from("memberships").select("id", { count: "exact", head: true })
      .eq("status", "active").lte("starts_at", membershipNow).gt("ends_at", membershipNow),
    userClient.rpc("get_gym_occupancy"),
  ]);

  if ([classes, shifts, availability, appointments, members, occupancy].some((result) => result.error)) {
    return reply({ error: "Operational data could not be loaded securely." }, 503);
  }
  const classRows = classes.data ?? [];
  const bookings = classRows.length
    ? await userClient.from("class_bookings").select("status")
        .in("class_id", classRows.map((row) => row.id)).limit(1000)
    : { data: [], error: null };
  if (bookings.error) return reply({ error: "Class attendance data could not be loaded." }, 503);

  const general = topics === "general operational summary";
  const summary: string[] = [];
  if (general || topics.includes("class") || topics.includes("attendance")) {
    const capacity = classRows.reduce((total, row) => total + (row.capacity ?? 0), 0);
    const attendance = (bookings.data ?? []).filter((row) => row.status === "attended").length;
    summary.push(`Bugün ${classRows.length} grup dersi, toplam ${capacity} kontenjan ve ${attendance} katılım kaydı var.`);
  }
  if (general || topics.includes("staff")) {
    summary.push(`Bugün ${shifts.count ?? 0} vardiya var. ${availability.count ?? 0} aktif müsaitlik kaydı yayımlanmış.`);
  }
  if (general || topics.includes("appointment")) {
    const rows = appointments.data ?? [];
    const pending = rows.filter((row) => row.status === "pending").length;
    const completed = rows.filter((row) => row.status === "completed").length;
    summary.push(`Bugün ${rows.length} PT randevusu var. ${pending} bekliyor, ${completed} tamamlandı.`);
  }
  if (general || topics.includes("occupancy")) {
    summary.push(occupancy.data == null ? "Salon doluluğu hesaplanamadı." : `Salon doluluğu %${occupancy.data}.`);
  }
  if (general || topics.includes("membership")) {
    summary.push(`${members.count ?? 0} aktif üyelik var.`);
  }
  return reply({
    answer: summary.join("\n\n"),
    disclaimer: "Özet salon sunucusunda hazırlanır. Operasyon verileri harici yapay zekâya gönderilmez.",
  });
}));
