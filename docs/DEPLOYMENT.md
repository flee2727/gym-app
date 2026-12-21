# Kurulum ve dağıtım notları

## Supabase veritabanı

1. Supabase projesi oluştur.
2. Supabase CLI ile giriş yap ve projeyi bağla:
   `supabase login`
   `supabase link --project-ref PROJECT_REF`
3. Migration'ları sırayla uygula: `supabase db push`
4. Örnek egzersizleri yükle: `supabase db seed`

## Migration kapsamı

`supabase db push` komutu Stage 1 çekirdek şema, Stage 2 antrenman/beslenme ve Stage 3 grup dersleri, rezervasyonlar, üyelik dondurma talepleri, duyurular ve şikâyet tablolarını sırayla uygular. Uygulamadan önce Supabase projesinin yedeğini al ve migration çıktısını kontrol et.

## Güvenlik migration'ları (21 Aralık 2026)

`20261221180000_push_delivery_hardening.sql` ve
`20261221181000_ai_budget_and_minor_safety.sql` sırayla uygulanır. İkincisi
`reserve_ai_request` fonksiyonunu oluşturur; bu fonksiyon yoksa AI edge
function'ları 503 döner.

Push zamanlayıcısı için `pg_cron`, `pg_net` ve Vault sırları gerekir:

```sql
select vault.create_secret('https://<proje>.supabase.co/functions/v1/push-delivery', 'h2h_push_worker_url');
select vault.create_secret('<uzun-rastgele-deger>', 'h2h_push_worker_secret');
```

Vault yoksa migration uyarı verir ve zamanlama Supabase Dashboard > Cron
üzerinden manuel kurulur. Edge function sırları:

```bash
supabase secrets set FCM_SERVICE_ACCOUNT_JSON="$(cat service-account.json)"
supabase secrets set PUSH_WORKER_SECRET='<uzun-rastgele-deger>'
supabase secrets set AI_TRANSFER_APPROVED='true'   # hukuk incelemesi sonrası
```

Uygulama sonrası doğrulama:

```bash
eval "$(supabase status -o env)"
psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/security_boundary_smoke.sql
psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/rls_role_matrix_test.sql
```

Ayrıntılar: `docs/security-audit-20261221.md`,
`docs/kvkk-teknik-kontrol-listesi.md`, `docs/RELEASE_SIGNING_CHECKLIST.md`.

## AI öğün analizi Edge Function

`supabase functions deploy meal-analysis`

`supabase secrets set AI_API_KEY='SUNUCU_TARAFINDA_TUTULAN_API_ANAHTARI'`

İsteğe bağlı model: `supabase secrets set AI_MODEL='gpt-4o-mini'`. Anahtar Flutter içine veya Git deposuna konulmaz. Öğün analizi yaklaşık tahmin üretir; tıbbi öneri değildir.

## Üyelik sözleşmesi

Türkçe örnek metin `docs/CONTRACT_TEMPLATE_TR.md` içindedir. Köşeli parantezli işletme bilgileri doldurulmalı ve gerçek kullanımdan önce hukukçu incelemesinden geçirilmelidir. Uygulama onboarding ekranında taslak metni tam olarak gösterir. İşletmeye özel taraf/ücret/iptal koşulları ve imzalanan son metin üretim öncesinde işletme tarafından düzenlenmeli ve hukukçu incelemesinden geçirilmelidir.

## Flutter

`cd mobile`
`flutter pub get`
`flutter analyze`
`flutter test`
`flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`

Anon/public key mobil istemcide kullanılabilir; service-role key hiçbir zaman mobil uygulamaya eklenmez.


## İşletme paneli – üyelik ve takip modülleri

- **Üyelik ve paketler:** İşletme operasyonları ekranından paket oluşturulabilir, paketler pasife alınabilir ve seçilen üyeye başlangıç tarihiyle üyelik tanımlanabilir. Süre, paketin `duration_days` alanından hesaplanır.
- **Üye takibi:** Üyeliği sona eren/olmayan, 7 gün içinde bitecek ve son 14 günde giriş kaydı bulunmayan üyeler listelenir. Bu ekran yalnızca üyelik ve giriş kayıtlarını kullanır; sağlık formu veya özel mesaj verilerini açmaz.
- **Personel ilerleme görünümü:** PT paneli son antrenman setlerini; diyetisyen paneli ise son su kayıtlarının toplamını ve öğün kayıtlarını gösterir.
- Bu ekranlar için Stage 1–3 migration'larının Supabase projesine uygulanmış ve RLS politikalarının etkin olması gerekir. Kodun GitHub'a eklenmiş olması veritabanının otomatik güncellendiği anlamına gelmez.


## Birebir PT programı ve randevu akışı

- PT panelinde hazır program listesi veya herkese açık program paylaşımı bulunmaz. PT, yalnızca kendisine aktif atanmış danışanı seçerek o kişiye özel program oluşturur.
- Program düzenleyicide 1–7 antrenman günü eklenebilir. Her günün adı, egzersizleri, set sayısı, tekrar hedefi, hedef ağırlığı, dinlenme süresi ve teknik notları ayrı ayrı belirlenir.
- Kaydetme işlemi programı seçilen danışanın `member_id` alanıyla oluşturur. Üye yalnızca kendi aktif programlarını görür; PT ise yalnızca aktif ataması bulunan danışanın programlarını yönetebilir.
- Egzersiz kataloğu ortak hareket listesidir; bu katalog bir hazır antrenman programı değildir. Program yapısı ve egzersiz seçimi PT tarafından danışana özel oluşturulur.
- Üye Takvim sekmesinden kendisine atanmış PT'den 60 dakikalık birebir seans talep edebilir. Talep PT panelindeki **Birebir PT randevuları** ekranına düşer; PT onaylayabilir, reddedebilir veya tamamlandı olarak işaretleyebilir.
- Randevu ve kişisel program akışları Stage 1–3 veritabanı migration'larının uygulanmasını ve PT atamalarının oluşturulmasını gerektirir.


## Stage 4 – bireysel diyetisyen planları

- `202612160004_individual_nutrition_plans.sql` migration'ı uygulanmalıdır.
- Diyetisyen, yalnızca kendisine aktif atanmış danışanı seçerek beslenme planı oluşturur. Plan adı, genel not, öğün türü, öğün içeriği ve isteğe bağlı makro/kalori değerlerini belirler.
- Plan ve öğünleri yalnızca ilgili danışana atanır. Üye Beslenme ekranında kendisine atanmış aktif planları görür.
- Genel bir hazır beslenme programı kataloğu yoktur. Öğün önerileri diyetisyen tarafından danışana özel hazırlanır.
- Kalori ve makro alanları bilgilendirme/planlama girdileridir; uygulama tıbbi teşhis veya tedavi önerisi üretmez. Sağlık durumuna göre planlama yetkin sağlık profesyonelinin sorumluluğundadır.


## İlk giriş – spor geçmişi ve isteğe bağlı sağlık beyanı

- Üye ilk kez giriş yaptığında, onboarding tamamlanmamışsa Spor Geçmişim ve Sağlık Bilgilerim ekranı açılır.
- Spor deneyimi; hiç, 1 aydan az, 1–3, 3–6, 6–12 ay ve 1 yıldan fazla seçenekleriyle alınır.
- Sağlık durumu beyanı ayrı açık rızaya bağlıdır. Rıza verilmezse sağlık seçimi/açıklaması veritabanına yazılmaz; spor geçmişi yine kaydedilebilir.
- Form yalnızca üyenin kendi beyanını tutar. Otomatik tıbbi risk sınıflandırması yapılmaz; `risk_level` değeri `unknown` bırakılır.
- KVKK aydınlatma metninin gerçek ve hukuken onaylanmış sürümü yayına alınmadan önce işletme tarafından eklenmelidir. Bu geliştirme hukuki onay yerine geçmez.
- `Onayla ve Gönder` sonrasında üye ana ekrana yönlendirilir. Onboarding tamamlanma kontrolü sağlık verisi açık rızasını zorunlu tutmaz.


## Stage 5 – PT gelişim takibi ve beslenme planı sürümleri

- `202612160005_pt_progress_and_nutrition_history.sql` migration'ı Stage 1–4 sonrasında uygulanmalıdır.
- PT, yalnızca aktif olarak kendisine atanmış üyeler için kilo, yağ oranı, bel/göğüs/kol/bacak ölçümleri ve kısa takip notu ekleyebilir.
- PT gelişim ekranı ölçüm geçmişini ve üyenin kaydettiği antrenman setlerini birlikte gösterir. Ölçümler sağlık/beden verisi olduğundan yalnızca üye ve aktif atanmış PT erişebilir.
- Diyetisyen yeni plan gönderdiğinde önceki aktif plan arşivlenir; yeni plan sürüm numarası alır. İşlem `create_individual_nutrition_plan` RPC'si içinde atomik yürütülür.
- Diyetisyen danışan kartından plan geçmişini; üye ise yalnızca güncel aktif planını görür.
- Üye onboarding kontrolü `intake_version >= 2` şartını arar. Bu nedenle mevcut üyeler de yeni spor geçmişi/sağlık beyanı ekranını bir kez tamamlamadan üye sekmelerine erişemez.
- Ekran yalnızca üye rolü için zorunludur; PT, diyetisyen, resepsiyon ve işletme hesaplarına üye sağlık formu dayatılmaz.
- Sağlık verisi açık rızası isteğe bağlıdır. Rıza verilmezse yalnızca spor geçmişi ve rıza verilmediği bilgisi saklanır; sağlık seçimi ve serbest metin saklanmaz.
- Canlı Supabase veritabanına uygulama öncesi Stage 1–5 migration sırası, mevcut tablolar, RLS politikaları, fonksiyonlar ve yedek kontrol edilmelidir. Bu repo commit'leri migration'ların canlı veritabanına uygulandığı anlamına gelmez.


## Stage 6 – atomik birebir PT programı kaydı

- `202612160006_atomic_pt_workout_programs.sql` Stage 1–5 sonrasında uygulanmalıdır.
- PT programı, günleri ve egzersizleri tek bir veritabanı RPC işlemiyle kaydedilir. Herhangi bir egzersiz veya gün kaydı başarısız olursa işlem bütünüyle geri alınır; yarım program bırakılmaz.
- Yeni program oluşturulurken aynı üyenin önceki aktif programı arşivlenir. Yeni program yalnızca seçilen üyeye atanır.
- RPC, oturum açmış kullanıcının seçilen üyeye aktif PT ataması olduğunu sunucu tarafında doğrular. İstemciden PT kimliği kabul etmez.
- Bu migration henüz canlı Supabase projesine uygulanmış değildir. Uygulamadan önce yedek alınmalı ve Stage 1–6 sırası doğrulanmalıdır.


## Stage 7 – resepsiyon ve güvenli giriş/çıkış

- `202612160007_secure_reception_checkins.sql` Stage 1–6 sonrasında uygulanmalıdır.
- Resepsiyon paneli üye adı/telefon araması, üyelik geçerliliği ve açık giriş kaydını gösterir.
- Giriş işlemi yalnızca sunucu RPC'si üzerinden yapılır; üye hesabı ve başlangıç/bitiş tarihleriyle aktif üyelik veritabanında tekrar doğrulanır.
- Aynı üye için eşzamanlı birden fazla açık giriş kaydı veritabanı unique index'i ile engellenir.
- Çıkış işlemi de yetkili resepsiyon/işletme hesabı tarafından sunucu RPC'si üzerinden kaydedilir. Resepsiyonun check-in tablosuna doğrudan INSERT/UPDATE yetkisi kaldırılmıştır.
- Canlı veritabanına uygulamadan önce yedek ve Stage 1–7 migration sırası kontrol edilmelidir.


## Stage 8 – grup dersi katılım takibi

- `202612160008_group_class_attendance.sql` Stage 1–7 sonrasında uygulanmalıdır.
- İşletme, resepsiyon ve ilgili dersin atanmış eğitmeni rezervasyon listesini görüntüleyebilir.
- Yetkili personel rezervasyonu **Katıldı** veya **Katılmadı** olarak işaretleyebilir. Üye kendi rezervasyonunu iptal etme yetkisini korur.
- Katılım değişikliği sunucu tarafında yetki kontrolü yapan `mark_group_class_attendance` RPC'si üzerinden yürür ve `audit_log` tablosuna kaydedilir.
- Grup dersi katılım ekranı işletme operasyonları panelinden açılır. Stage 8 henüz canlı Supabase'e uygulanmamıştır.


## Grup dersleri yönetimi

- İşletme panelindeki **Grup dersleri** ekranı yöneticinin ders eklemesini, mevcut dersin adını/açıklamasını/tarih-saatini/kontenjanını düzenlemesini ve dersi yayından kaldırıp yeniden yayınlamasını sağlar.
- Ayrı eğitmen atama veya eğitmen programı yönetim modülü kapsamda değildir.
- Yayından kaldırılan ders üyelere yeni rezervasyon için gösterilmez; geçmiş rezervasyon ve katılım kayıtları korunur.
- Katılım takibi ayrı ekrandadır ve yalnızca rezervasyon durumlarını yönetir.


## Stage 9 – personel vardiyası ve üye görünür çalışma saatleri

- `202612160009_staff_shifts_availability.sql` Stage 1–8 sonrasında uygulanmalıdır.
- Personel vardiyaları ve izin talepleri yalnızca salon sahibi rolü tarafından okunup yönetilebilir. PT, diyetisyen ve resepsiyon vardiya/izin tablolarına erişemez.
- Eğitmenlerin üyelere gösterilen çalışma saatleri ayrı `staff_availability` tablosundadır. Üyeler yalnızca aktif olarak yayınlanmış saatleri ve ilgili eğitmen adını görür.
- PT/diyetisyen kendi yayınladığı uygunluk saatlerini yönetebilir; bu ekran personel vardiyası veya izin onayı değildir.
- Üye görünümü Takvim sekmesindeki **Eğitmen çalışma saatleri** bağlantısından açılır.
- Stage 9 migration canlı veritabanına uygulanmamıştır.


## Stage 10 – güvenli üyelik atama ve sonlandırma

- `202612160010_membership_admin_rpc.sql` Stage 1–9 sonrasında uygulanmalıdır.
- Üyelik atama işlemi tek RPC işlemi içinde yürütülür; aynı üyeye yeni aktif paket atanırken eski aktif üyelik sonlandırılır.
- Paket aktifliği ve üye rolü sunucuda doğrulanır. Atama/sonlandırma işlemleri `audit_log` tablosuna yazılır.
- Üyelik yönetimi yalnızca salon sahibi tarafından yapılır. Stage 10 canlı Supabase'e uygulanmamıştır.


## Stage 11 – operasyon raporları, uygunluk kontrollü randevu ve bildirim kuyruğu

- `202612160011_reports_appointments_notifications.sql` Stage 1–10 sonrasında uygulanmalıdır.
- Üyelik ataması artık yalnızca tarih aralığı gerçekten çakışan aktif üyelikleri sonlandırır; ileri tarihli, çakışmayan paketleri yanlışlıkla kapatmaz. Üye satırı kilitlenerek eşzamanlı atama riski azaltılır.
- Resepsiyon ve salon sahibi günlük giriş/çıkış raporunu; rezervasyon/katılım raporunu toplu sayılar üzerinden görür. Rapor RPC'leri üye sağlık verisi veya özel mesaj içermez.
- Üye PT randevusu isterken seçilen 60 dakikalık aralık, PT'nin yayınladığı aktif çalışma saati ve mevcut randevularla sunucu tarafında doğrulanır. Mobil istemcinin doğrudan randevu INSERT yetkisi kaldırılır.
- Grup dersi rezervasyonu/katılımı ve PT randevusu olayları `notification_outbox` kuyruğuna eklenir. Üyelik bitimine 7 gün/1 gün kala hatırlatma üretmek için `enqueue_membership_reminders()` fonksiyonu zamanlanmış olarak çalıştırılmalıdır (ör. Supabase Cron ile 15 dakikada bir).
- **Önemli:** Bu aşama bildirim olaylarını güvenli sunucu kuyruğuna yazar; FCM/APNs teslimat işçisi ve cihaz token kayıt akışı bu commit ile canlıya alınmış değildir. Bildirimlerin telefona ulaştığı iddia edilmez. Teslimat için sunucu tarafı worker, FCM kimlik bilgileri ve token yaşam döngüsü ayrıca kurulmalıdır.
- Rapor ekranı hem resepsiyon panelinden hem işletme operasyonlarından açılır. Salon sahibi vardiya/izin geçmişini görüntüler ve izin kaydı ekler; bu veriler sadece owner rolüne açıktır.

## Otomatik kalite kontrolü

- `.github/workflows/flutter-ci.yml` her push ve pull request'te Flutter bağımlılıklarını kurar, `flutter analyze`, `flutter test` ve Android debug APK derlemesini çalıştırır.
- Şema güvenlik kontrolleri için test veritabanında `psql -f supabase/tests/security_boundary_smoke.sql` çalıştırılabilir. Bu kontrol RLS'yi farklı kullanıcı rolleriyle uçtan uca taklit etmez.
- GitHub Actions'ın yeşil olması gerçek cihaz testi veya Supabase canlı RLS testi yerine geçmez. Veritabanı migration'ları canlı projeye ayrıca, yedek ve kontrollü test sonrası uygulanmalıdır.


## Stage 12 – salon iletişim telefonu

- `202612160012_gym_contact_phone.sql` migration'ı Stage 1–11 sonrasında uygulanmalıdır.
- Salon sahibi, Salon Ayarları ekranından salonun genel iletişim telefonunu kaydeder veya günceller.
- Telefon numarası oturum açmış üyelerin Profilim ekranında salon adıyla birlikte görüntülenir; dokunulduğunda cihazın telefon arama ekranı açılır.
- Telefon alanı boş bırakılabilir. Numara henüz verilmediyse uygulama sahte/örnek bir numara göstermez.
- `url_launcher` Flutter bağımlılığı eklendi; `flutter pub get` ile kilit dosyası güncellenmelidir.
- Telefon numarası herkese açık internet sayfasında yayınlanmaz; yalnızca oturum açmış uygulama kullanıcılarına gösterilir. Salon ayarlarını değiştirme yetkisi mevcut RLS uyarınca owner rolündedir.


## Stage 13 – işletmeye özel KVKK aydınlatma metni

- `202612160013_kvkk_notice_configuration.sql` Stage 1–12 sonrasında uygulanmalıdır.
- Salon sahibi, **Salon Ayarları** ekranına işletmenin kendi KVKK aydınlatma metnini ve sürümünü girer.
- Üye onboarding ekranı bu metni sunar; metin yoksa veya geçerli uzunlukta değilse onboarding tamamlanmaz.
- Metin sürümü değiştiğinde üye yeni sürümü yeniden görüp onaylamalıdır. İşletme metni hukukçu incelemesinden geçirmelidir; uygulama hukuki uygunluğu doğrulamaz.

## Stage 14 – atomik ve sunucu kontrollü onboarding

- `202612160014_atomic_member_onboarding.sql` Stage 1–13 sonrasında uygulanmalıdır.
- Üyenin KVKK metni sürümü, sözleşme kabulü ve sağlık formu tek bir SECURITY DEFINER RPC işlemi içinde kaydedilir. İşlem başarısız olursa kısmi kabul kaydı oluşmaz.
- İstemcinin `consents` ve `contracts` tablolarına doğrudan INSERT yetkisi kaldırılır. RPC, kullanıcının üye rolünü ve işletmenin güncel KVKK metin sürümünü sunucuda doğrular.
- Sağlık verisi açık rızası isteğe bağlı kalır. Rıza yoksa hassas sağlık alanları sunucu tarafında temizlenerek kaydedilmez; yalnızca spor geçmişi, rıza durumu ve form sürümü tutulur.
- Eski KVKK sürümünü kabul etmiş üyeler, işletme yeni bir sürüm yayınladığında güncel metni yeniden onaylamadan üye ekranlarına geçemez.

## Migration sırası güncellemesi

Stage 1–21 migration'ları sırayla uygulanmalıdır. Bu depodaki migration dosyalarının bulunması, canlı Supabase projesine uygulandıkları anlamına gelmez. Önce yedek alınmalı, staging/test projesinde migration ve RLS testleri çalıştırılmalı, ardından kontrollü canlı dağıtım yapılmalıdır.


## Stage 15 – ayrıcalıklı RPC'lerde kapalı varsayılan yetkilendirme

- `202612160015_fail_closed_rpc_authorization.sql` Stage 1–14 sonrasında uygulanmalıdır.
- Resepsiyon giriş/çıkış, grup dersi katılımı, operasyon raporları ve PT randevu talebi RPC'leri kullanıcı rolü eksik veya geçersiz olduğunda erişimi reddeder.
- PT randevu talepleri, aynı PT veya üye için eşzamanlı çakışan talepleri azaltmak amacıyla işlem seviyesinde advisory lock kullanır.
- Onboarding RPC'si de üye rolünü sunucu tarafında açıkça doğrular. Yetki kontrolü belirsiz/null sonuç verirse işlem reddedilir.


## Stage 16 – işletmeye özel üyelik sözleşmesi

- `202612160016_membership_contract_configuration.sql` Stage 1–15 sonrasında uygulanmalıdır.
- Salon sahibi, Salon Ayarları ekranından kendi üyelik sözleşmesini ve sürümünü tanımlar. Taslak metin en az 200 karakter olmalıdır ve hukukçu incelemesi gerekir.
- Üye, onboarding sırasında güncel sözleşmenin tam metnini okuyup ayrı kabul kutusunu işaretler; adını yazarak kabulünü tamamlar.
- Sunucu, KVKK ve sözleşme sürümlerinin halen güncel olduğunu doğrular; sözleşme metninin SHA-256 özetini veritabanında saklar.
- Sözleşme metni değiştiğinde sürüm numarası da artırılmalıdır. Eski sürümü kabul eden üyeler güncel sürümü yeniden kabul eder.
- Bu uygulama akışı elektronik imza mevzuatına uygun nitelikli elektronik imza iddiasında bulunmaz; üyeden alınan beyan, uygulama içi kabul kaydıdır.


## Stage 17 – uygulama içi bildirim kutusu

- `202612160017_in_app_notification_inbox.sql` Stage 1–16 sonrasında uygulanmalıdır.
- Üyeler, PT/diyetisyen, resepsiyon ve salon sahibi kendi panellerindeki zil simgesinden kendilerine ait bildirimleri görüntüler. Bildirime dokununca okundu bilgisi sunucu RPC'siyle kaydedilir.
- RLS yalnızca bildirimin alıcısına okuma izni verir; okundu bilgisi de alıcı kimliği kontrol edilen RPC ile değiştirilir.
- Grup dersi rezervasyonu/katılımı, PT randevu talebi/durum değişikliği ve zamanlanmış üyelik hatırlatmaları kuyrukta oluştuğunda uygulama içi kutuda görünür.
- **Telefon push bildirimi hâlâ ayrı iştir:** FCM cihaz token kaydı ve sunucu teslimat worker'ı bu aşamada eklenmedi. Bu nedenle uygulama içi kutu ile Android push bildirimi birbirinden ayrı değerlendirilmelidir.


## Stage 18 – üyelik bitiş hatırlatmalarının zamanlanması

- `202612160018_membership_reminder_schedule.sql` Stage 1–17 sonrasında uygulanmalıdır.
- Migration, Supabase projesinde `pg_cron` etkinse üyelik hatırlatma üretimini 15 dakikada bir çalışacak şekilde zamanlar. Aynı isimdeki eski görev varsa yenisiyle değiştirilir.
- `pg_cron` etkin değilse migration hata vermez; Supabase Dashboard üzerinden eklentiyi etkinleştirip `public.enqueue_membership_reminders()` fonksiyonunu 15 dakikada bir çağıran `gym-membership-reminders` görevini tanımlayın.
- Bu zamanlama yalnızca bildirimleri uygulama içi kuyruğa ekler. Android push teslimatı için FCM token kayıt ve teslimat worker'ı ayrıca gereklidir.


## Stage 19 – üyelik dondurma onayının gerçek etkisi

- `202612160019_membership_freeze_enforcement.sql` Stage 1–18 sonrasında uygulanmalıdır.
- Salon sahibi dondurma talebini onayladığında veya reddettiğinde doğrudan tablo güncellemesi yerine yetkili RPC çalışır.
- Onay öncesi tarih aralığı, salonun dondurma gün sınırı, aktif üyelik kapsamı ve diğer onaylı dondurma aralıkları doğrulanır.
- Onaylanan gün sayısı üyeliğin bitiş tarihine eklenir. Onaylı dondurma günlerinde resepsiyon giriş RPC'si üyeyi içeri almaz.
- Üye Profilim ekranında dondurma taleplerinin bekleyen/onaylanan/reddedilen durumlarını görebilir. İşlem audit_log kaydına yazılır.


## Stage 20 – KVKK ve sözleşme sürüm değişikliği koruması

- `202612160020_legal_document_version_guard.sql` Stage 1–19 sonrasında uygulanmalıdır.
- KVKK aydınlatma metni veya üyelik sözleşmesi değiştirildiğinde aynı sürüm numarasıyla kaydetme veritabanı trigger'ı tarafından reddedilir.
- Böylece yalnızca uygulama arayüzüne güvenilmez; metin değişikliği sürüm artışıyla yapılır ve üyeler güncel metni yeniden onaylamak zorunda kalır.


## Stage 21 – üyelik bitirme ve yenileme yarış koşulu koruması

- `202612160021_serialized_membership_termination.sql` Stage 1–20 sonrasında uygulanmalıdır.
- Üyelik atama ve bitirme işlemleri üye başına aynı transaction advisory lock'u kullanır. Eşzamanlı iki yönetici işleminin üyelik durumunu birbiriyle çakıştırması önlenir.
- Bitirme işlemi de aktör, üyelik ve işlem ayrıntılarıyla audit_log kaydı üretir.
