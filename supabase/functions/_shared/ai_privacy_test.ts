import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { aiPolicyVersion, aiResponse, educationTopic, readQuestion, requestEducation } from "./ai_gateway.ts";
import { ownerTopics } from "./ai_privacy.ts";

test("owner questions reduce to fixed topics for local summaries", () => {
  assert.equal(
    ownerTopics("Ad Soyad: Örnek Kişi; vardiya ve randevu; test@example.invalid"),
    "PT appointment counts; staff shift coverage and availability",
  );
  assert.equal(ownerTopics("random private text"), "general operational summary");
});

test("provider receives only a fixed education prompt and no caller metadata", async () => {
  const privateInput = "Örnek Kişi, test@example.invalid, sağ diz ameliyatı; nasıl ısınmalıyım?";
  const transport: typeof fetch = async (url, init) => {
    assert.equal(url, "https://api.groq.com/openai/v1/chat/completions");
    assert.equal(init?.redirect, "error");
    assert.deepEqual(new Headers(init.headers).get("authorization"), "Bearer synthetic-test-key");
    const payload = JSON.parse(String(init.body));
    assert.deepEqual(Object.keys(payload).sort(), ["max_tokens", "messages", "model", "temperature"]);
    assert.equal(payload.messages[1].content, "Explain what a gentle general warm-up is.");
    assert.doesNotMatch(String(init.body), /Örnek|example\.invalid|ameliyat/);
    return Response.json({ choices: [{ message: { content: "Genel yanıt" } }] });
  };
  assert.equal(
    await requestEducation(educationTopic(privateInput), { enabled: "true", key: "synthetic-test-key" }, transport),
    "Genel yanıt",
  );
});

test("disabled configuration, missing keys and forged topics never call transport", async () => {
  let calls = 0;
  const transport: typeof fetch = async () => {
    calls++;
    throw new Error("Unexpected request");
  };
  assert.equal(await requestEducation("warmup", { key: "test" }, transport), null);
  assert.equal(await requestEducation("warmup", { enabled: "false", key: "test" }, transport), null);
  assert.equal(await requestEducation("warmup", { enabled: "true" }, transport), null);
  assert.equal(await requestEducation("constructor" as "warmup", { enabled: "true", key: "test" }, transport), null);
  assert.equal(calls, 0);
});

test("oversized and malformed questions are refused", async () => {
  assert.equal(await readQuestion(new Request("https://test.invalid", { method: "POST", body: "{bad" })), 400);
  assert.equal(await readQuestion(new Request("https://test.invalid", { method: "POST", body: "x".repeat(16385) })), 413);
  assert.equal(await readQuestion(new Request("https://test.invalid", { method: "POST", body: '{"message":"  ısınma  "}' })), "ısınma");
});

test("all Edge functions declare their egress scope and use only the shared gateway", () => {
  for (const [file, scope] of [
    ["owner-assistant", "local-operations"],
    ["sports-assistant", "general-education"],
    ["meal-analysis", "blocked-personal-data"],
  ] as const) {
    const source = readFileSync(new URL(`../${file}/index.ts`, import.meta.url), "utf8");
    assert.ok(source.includes(`aiResponse("${scope}")`));
    assert.doesNotMatch(source, /\bfetch\s*\(|api\.groq\.com/);
    if (file !== "sports-assistant") assert.doesNotMatch(source, /requestEducation/);
    if (file === "meal-analysis") assert.doesNotMatch(source, /\.from\(|request\.body|readQuestion/);
    if (file === "sports-assistant") assert.doesNotMatch(source, /workout_logs|workout_programs|full_name|guardian_review_recorded/);
    const response = aiResponse(scope).preflight();
    assert.equal(response.status, 204);
    assert.equal(response.headers.get("X-H2H-AI-Policy"), aiPolicyVersion);
    assert.equal(response.headers.get("X-H2H-AI-Scope"), scope);
  }
});
