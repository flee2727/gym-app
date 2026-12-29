/** Local-only filtering. Never log input or redacted matches. */
export function redactPersonalText(input: string, knownNames: string[] = []): string {
  let text = input.normalize("NFKC").replace(/[\u200B-\u200D\uFEFF]/g, "");
  for (const name of [...new Set(knownNames)].sort((a,b) => b.length-a.length)) {
    const normalized = name.normalize("NFKC").trim();
    if (normalized.length < 2) continue;
    const escaped = Array.from(normalized).map((ch) => /[iİıI]/u.test(ch) ? "[iİıI]" : ch.replace(/[-/\\^$*+?.()|[\]{}]/g, "\\$&")).join("");
    text = text.replace(new RegExp(escaped, "giu"), "[PERSON]");
  }
  return text
    .replace(/\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b/giu, "[EMAIL]")
    .replace(/\bTR(?:[\s-]*\d){24}\b/giu, "[IBAN]")
    .replace(/\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b/giu, "[ID]")
    .replace(/(?:https?:\/\/|www\.)[^\s]+/giu, "[URL]")
    .replace(/\b(?:sb_(?:secret|publishable)_[A-Za-z0-9_-]+|gsk_[A-Za-z0-9_-]+|eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+)\b/gu, "[SECRET]")
    .replace(/(?<![\p{L}\d])(?:\+?90[\s().-]*)?0?5(?:[\s().-]*\d){9}(?!\d)/gu, "[PHONE]")
    .replace(/(?<!\d)(?:\d[\s-]*){11,19}(?!\d)/gu, "[NUMBER]")
    .replace(/(?:ad\s*soyad|isim\s*soyisim|müşteri\s*adı|üye\s*adı|personel\s*adı|t\.?c\.?\s*kimlik|adres|şifre|parola|password|secret|api\s*key)\s*[:=]\s*[^\r\n;,]+/giu, "[PRIVATE]")
    .trim();
}

// Never transmit an owner's arbitrary pasted message: fixed topics only.
export function ownerTopics(question: string): string {
  const value = question.normalize("NFKC").toLocaleLowerCase("tr");
  const topics: [RegExp, string][] = [
    [/doluluk|salonda|yoğun|kapasite|occupancy/, "occupancy and capacity"],
    [/ders|grup|class/, "group class schedule and attendance"],
    [/randevu|appointment/, "PT appointment counts"],
    [/personel|vardiya|çalışan|antrenör|müsait|staff|shift/, "staff shift coverage and availability"],
    [/üyelik|member/, "active membership count"],
    [/yoklama|katılım|iptal|gelme|attendance|cancel/, "attendance and cancellations"],
  ];
  const selected = topics.filter(([pattern]) => pattern.test(value)).map(([,label]) => label);
  return selected.length ? selected.join("; ") : "general operational summary";
}

export function createPersonAliases() {
  const names = new Map<string,string>();
  return (name: unknown): string => {
    if (typeof name !== "string" || !name.trim()) return "Unassigned";
    const key = name.trim().normalize("NFKC").toLocaleLowerCase("tr");
    if (!names.has(key)) names.set(key, "Personel " + (names.size + 1));
    return names.get(key)!;
  };
}
