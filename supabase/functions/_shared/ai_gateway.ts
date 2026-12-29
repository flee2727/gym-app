export const aiPolicyVersion = "2026-12-no-personal-egress";

const lessons = {
  warmup: {
    prompt: "Explain what a gentle general warm-up is.",
    answer: "Isınmaya hafif hareketle başla. Ardından yapacağın hareketlerin daha kolay bir sürümünü dene. Ağrı hissedersen dur.",
  },
  technique: {
    prompt: "Explain how to learn a gym exercise safely, in general.",
    answer: "Önce hareketi düşük yükle ve kontrollü öğren. Bir hareketi bilmiyorsan antrenöründen göstermesini iste.",
  },
  rest: {
    prompt: "Explain the general role of rest days in exercise.",
    answer: "Dinlenme günleri toparlanmaya zaman tanır. Kendini iyi hissediyorsan rahat bir yürüyüş yapabilirsin.",
  },
  general: {
    prompt: "Explain how to build a gradual and sustainable general exercise habit.",
    answer: "Küçük ve düzenli adımlarla başla. Tempo ve zorluğu yavaş artır, dinlenmeye zaman ayır. Kişisel program için antrenörüne danış.",
  },
} as const;

type Lesson = keyof typeof lessons;

export function educationTopic(text: string): Lesson {
  const normalized = text.normalize("NFKC").toLocaleLowerCase("tr");
  if (/ısın|warm.up/u.test(normalized)) return "warmup";
  if (/teknik|hareket|technique/u.test(normalized)) return "technique";
  if (/dinlen|toparlan|rest/u.test(normalized)) return "rest";
  return "general";
}

export function localEducation(topic: Lesson): string {
  return lessons[topic].answer;
}

// The only provider transport. A caller supplies a closed topic, never messages,
// account data, timing metadata, or a user-supplied endpoint.
export async function requestEducation(
  topic: Lesson,
  configuration: { enabled?: string; key?: string; model?: string },
  transport: typeof fetch = fetch,
): Promise<string | null> {
  if (configuration.enabled !== "true" || !configuration.key || !Object.hasOwn(lessons, topic)) {
    return null;
  }
  try {
    const response = await transport("https://api.groq.com/openai/v1/chat/completions", {
      method: "POST",
      redirect: "error",
      signal: AbortSignal.timeout(10000),
      headers: { Authorization: "Bearer " + configuration.key, "Content-Type": "application/json" },
      body: JSON.stringify({
        model: configuration.model || "openai/gpt-oss-20b",
        max_tokens: 300,
        temperature: 0.2,
        messages: [
          { role: "system", content: "Answer in Turkish. Provide only general, conservative exercise education. Do not personalize, give medical or diet advice, or recommend risky exercise." },
          { role: "user", content: lessons[topic].prompt },
        ],
      }),
    });
    if (!response.ok) return null;
    const data = await response.json();
    const answer = data?.choices?.[0]?.message?.content;
    return typeof answer === "string" ? answer.trim().slice(0, 2000) || null : null;
  } catch {
    return null;
  }
}

export function aiResponse(scope: "local-operations" | "general-education" | "blocked-personal-data") {
  const headers = {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "X-H2H-AI-Policy": aiPolicyVersion,
    "X-H2H-AI-Scope": scope,
  };
  return {
    preflight: () => new Response(null, { status: 204, headers }),
    reply: (body: unknown, status = 200) => Response.json(body, { status, headers }),
  };
}

export async function readQuestion(request: Request): Promise<string | number> {
  const maxBytes = 16 * 1024;
  if (Number(request.headers.get("content-length")) > maxBytes) return 413;
  const reader = request.body?.getReader();
  if (!reader) return 400;
  let size = 0;
  let raw = "";
  const decoder = new TextDecoder();
  try {
    while (true) {
      const part = await reader.read();
      if (part.done) break;
      size += part.value.byteLength;
      if (size > maxBytes) {
        await reader.cancel();
        return 413;
      }
      raw += decoder.decode(part.value, { stream: true });
    }
    const body = JSON.parse(raw + decoder.decode());
    const message = typeof body?.message === "string" ? body.message.trim() : "";
    return message.length > 0 && message.length <= 1200 ? message : 400;
  } catch {
    return 400;
  }
}
