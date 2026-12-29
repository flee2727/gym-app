import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { aiResponse } from "../_shared/ai_gateway.ts";
import { productionGuard } from "../_shared/production_guard.ts";

const { preflight, reply } = aiResponse("blocked-personal-data");

Deno.serve(productionGuard("meal-analysis", async (request) => {
  if (request.method === "OPTIONS") return preflight();
  if (request.method !== "POST") return reply({ error: "Method not allowed" }, 405);
  const authorization = request.headers.get("Authorization");
  if (!authorization) return reply({ error: "Authentication required" }, 401);
  const url = Deno.env.get("SUPABASE_URL");
  const anon = Deno.env.get("SUPABASE_ANON_KEY");
  if (!url || !anon) return reply({ error: "Server configuration missing" }, 500);
  const client = createClient(url, anon, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false },
  });
  const { data, error } = await client.auth.getUser();
  if (error || !data.user) return reply({ error: "Invalid session" }, 401);

  // Meal logging remains available. Do not read the body, query meals,
  // or create an outbound request while this data flow is unavailable.
  return reply({
    code: "personal_ai_transfer_disabled",
    error: "Öğünlerin kaydedilmeye devam eder. Harici yapay zekâ ile öğün analizi kapalı.",
  }, 403);
}));
