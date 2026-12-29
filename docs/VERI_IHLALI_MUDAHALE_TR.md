# H2HFITNESS — Veri ihlali müdahale prosedürü

Teknik prosedür taslağı; veri sorumlusu ve hukuk danışmanı tarafından işletmeye uyarlanıp onaylanmalıdır. Gerçek bir olayın meydana geldiği anlamına gelmez.

## Müdahale

1. Şüpheli olayı özel erişimli olay kaydına gir: olay numarası, öğrenme zamanı (UTC ve yerel), tespit kaynağı, sorumlu, etkilenen sistemler, kategoriler ve bilinen kapsam. Sağlık verilerini veya erişim anahtarlarını olay kaydına kopyalama.
2. Olay sorumlusunu ve veri sorumlusunun yetkili temsilcisini gecikmeden bilgilendir. Hukuk/gizlilik sorumlusunu dahil et.
3. Erişimi sınırla; etkilenmiş anahtarları kontrollü şekilde iptal et/değiştir, hatalı izinleri düzelt. Delilleri ve ilgili erişim kayıtlarını sınırlı erişimle muhafaza et. Başarısız erişimleri, oturumları ve servis çağrılarını incele.
4. Kişisel verilerin yetkisiz edinilmesi söz konusuysa kapsamı, veri kategorilerini, etkilenen kişi gruplarını (özellikle çocuklar/sağlık verileri), riskleri ve alınan önlemleri belirle. Henüz kesinleşmeyen bilgileri ayrı kaydet.
5. KVKK Kurulunun 2019/10 sayılı kararına göre bildirim gereken olayda veri sorumlusunun ihlali öğrenmesinden itibaren gecikmeksizin, en geç 72 saat içerisinde Kurula bildirim yapılmasını organize et. Bilgiler tamamlanmamışsa eksiklerin gerekçesini ve takip planını kaydet; hukuki değerlendirmeyi bekletme. Etkilenen kişilere de makul en kısa sürede uygun yöntemle bilgi verilmesini organize et. Otomatik bildirim yapma: yetkili veri sorumlusu doğrulanmış bilgileri gözden geçirip gönderir.
6. Düzeltme sonrası RLS, yetki matrisi, anahtar dağıtımı ve regresyon testlerini çalıştır; olay kapanış raporu ve tekrarını önleme planı hazırla.

## Yayın öncesi kontrol

- Veri sorumlusunun gerçek ticari kimliği, başvuru adresi, temsilci ve olay sorumlusu işletmece doğrulanmalı.
- Kampanya SMS/e-posta özelliği yetkili onay kaydı, kanal bazlı ret, gönderim anında yeniden kontrol ve gerekli İYS süreçleri kurulmadan devreye alınmamalı. İşlemsel bildirimler pazarlama onayı olarak yorumlanmamalı.
- Uygulama içi ödeme eklenirse sipariş öncesi sağlayıcı, hizmet, toplam bedel, ödeme ve ifa, iptal/cayma koşulları; kalıcı ortamda bilgilendirme ve talep kanalı doğrulanmalı. Mevcut fiyat kataloğu tek başına ödeme akışı değildir.
- Sağlık ve diğer özel nitelikli veriler ile yurt dışına aktarım koşulları ayrıca değerlendirilmelidir.
- Supabase Security Advisor uyarıları tek tek incelenmeli; ayrıcalıklı RPC'leri topluca kapatmak yerine çağıran kimliği ve hedef satır yetkileri test edilmeli.

Resmî kaynaklar:
- https://www.kvkk.gov.tr/Icerik/5362/Veri-Ihlali-Bildirimi
- https://www.kvkk.gov.tr/Icerik/2033/Aydinlatma-Yukumlulugu-
- https://tuketici.ticaret.gov.tr/yayinlar/tuketici-bilgi-rehberi/mesafeli-sozlesmeler-hakkinda-bilgilendirme
- https://sivas.ticaret.gov.tr/sikca-sorulan-sorular/ticari-elektronik-ileti-ile-ilgili-sorular
