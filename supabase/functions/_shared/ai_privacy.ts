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
