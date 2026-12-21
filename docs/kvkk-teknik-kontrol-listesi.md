# KVKK teknik kontrol listesi ve hukuk incelemesi

Bu belge teknik durumu kaydeder. Hukuki uygunluk, açık rıza geçerliliği veya
veri işleyen sözleşmelerinin yeterliliği hakkında görüş vermez. "Tamam" olarak
işaretlenen maddeler yalnızca yazılım tarafındaki teknik kontrolleri anlatır.
Hukuk incelemesi ve kurum onayı olmadan canlıya alınmamalıdır.

## 1. Veri envanteri

| Veri | Tablo / yer | Amaç | Erişim |
| --- | --- | --- | --- |
| Hesap ve iletişim | `profiles` | Üyelik yönetimi | Üye kendi kaydı; owner/personel rolüne göre |
| Üyelik ve ödeme durumu | `memberships`, `membership_packages` | Üyelik takibi | Üye kendi; owner/reception |
| Sağlık formu | `health_forms` | Antrenman güvenliği | Yalnızca açık sağlık rızası + owner (auditli RPC) veya atanmış PT/diyetisyen |
| Ölçümler | `body_metrics`, `measurement_consent` | Antrenman planı | Yetişkin doğrulaması + ölçüm rızası |
| Beslenme | `meals`, `nutrition_plans` | Beslenme takibi | Üye, atanmış PT/diyetisyen, owner (rıza koşuluyla) |
| AI metni | `meal_analyses`, AI edge function | İsteğe bağlı tahmin | AI aktarım rızası + yetişkin doğrulaması |
| Push token | `push_devices` | Bildirim teslimatı | Üye kendi cihazı; service_role gönderim |
| Bildirim | `notification_outbox` | İşlemsel bildirim | Alıcı; owner |
| Denetim kaydı | `audit_log` | Kötüye kullanım izi | Owner okur; yazma yalnızca definer fonksiyonlar |
| Yaş doğrulama | `age_verification`, `adult_measurement_eligibility` | Küçük koruması | Owner kaydeder; üye kendi durumunu görür |
| Silme talebi | `account_deletion_requests` | Hak kullanımı | Üye talep eder; owner işler |

## 2. Teknik olarak uygulanan kontroller

- [x] Tüm public tablolarda RLS açık; istemci rolüne tablo/kolon bazlı en az
      yetki verildi.
- [x] Sağlık verisi okuma `public.has_current_health_consent(member)` koşuluna
      bağlı. Rıza geri çekilince PT/diyetisyen ve owner erişimi aynı işlemde
      kapanır (`rls_role_matrix_test.sql`).
- [x] Owner sağlık formunu doğrudan okuyamaz; yalnızca
      `owner_get_health_form` RPC'si ile okur ve her okuma `audit_log`'a yazılır.
- [x] Doğrulanmış küçüklerde sağlık rızası, AI aktarımı ve ölçüm uygunluğu
      kapalıdır (`20261221181000_ai_budget_and_minor_safety.sql`).
- [x] AI veri aktarımı `ai_transfer_permissions` + `AI_TRANSFER_APPROVED` kill
      switch + yetişkin doğrulaması ile korunur; saatlik kullanıcı bütçesi
      vardır (`reserve_ai_request`, service-role only).
- [x] Push token'ı cihaz kimliğine bağlıdır; başka hesap token devralamaz.
- [x] Push teslimatı `FOR UPDATE SKIP LOCKED` ile sahiplenilir; çift gönderim
      engellenir; kalıcı hatalar 8 denemede tüketilir.
- [x] Silme talebi akışı: `request_my_account_deletion`, owner işleme RPC'si ve
      `preview_retention_candidates` / saklama temizliği mevcut.
- [x] Loglarda token, parola, API anahtarı veya sağlık içeriği tutulmaz; FCM
      hata kaydı yalnızca durum kodu ve hata kodudur.
- [x] İstemciye `service_role` anahtarı verilmez; edge function sırları yalnızca
      Supabase secrets içinde tutulur.
- [x] Yaş, sağlık ve AI durumları için negatif yetki testleri vardır
      (`ai_and_minor_safety_test.sql`, `rls_role_matrix_test.sql`).

## 3. Dışarıdan tamamlanması gerekenler

- [ ] **Hukuk incelemesi:** KVKK aydınlatma metni, açık rıza metinleri, üyelik
      sözleşmesi, saklama ve imha politikası. Onay olmadan "uyumluyuz" ifadesi
      kullanılmamalıdır.
- [ ] **Veri işleyen sözleşmeleri:** Supabase (barındırma), Firebase/Google
      (push), Groq (AI), e-posta sağlayıcısı. Yurt dışı aktarım şartları ayrıca
      değerlendirilmelidir.
- [ ] **Aydınlatma ve açık rıza:** AI aktarımı, sağlık verisi ve pazarlama
      bildirimi için ayrı metinler; sürüm ve kanıt saklama.
- [ ] **VERBİS / kayıt yükümlülüğü:** İşletmenin niteliğine göre hukukçu
      değerlendirmesi.
- [ ] **Saklama süreleri:** Üyelik, sağlık, ölçüm, log ve yedekler için süre
      tanımı; otomatik imha testi.
- [ ] **Veri sahibi başvuru süreci:** Başvuru kanalı, yanıt süresi, kimlik
      doğrulama ve kayıt.
- [ ] **İhlal bildirimi:** Olay müdahale planı, 72 saat bildirimi ve iletişim
      listesi.
- [ ] **Yedeklerde silme:** Canlı silme sonrası yedeklerdeki verinin saklama
      süresi ve geri yükleme prosedürü.
- [ ] **Alt işleyen listesi ve erişim gözden geçirmesi:** Owner/personel
      hesaplarının periyodik yetki kontrolü.

## 4. Küçük kullanıcı akışı

1. Üye kaydı yaş doğrulaması olmadan sağlık/AI özelliklerini kullanamaz.
2. Owner, veli onayını ve doğum tarihini `owner_record_age_review` ile kaydeder.
3. Kayıt 18 yaş altı ise:
   - `is_verified_minor` true olur,
   - sağlık rızası ve ölçüm uygunluğu kapanır,
   - AI aktarım rızası reddedilir,
   - güç ligi sıralamasından hariç tutulur.
4. 18 yaşına gelindiğinde owner yeni bir yaş incelemesi kaydedene kadar bu
   sınırlar açılmaz.
5. Veli adına self-servis onay akışı yoktur; veli doğrulaması işletme
   tarafından kaydedilir. Bu akışın hukuki dayanağı hukuk incelemesi
   gerektirir.

## 5. Veri silme ve rıza geri çekme

- Üye `request_my_account_deletion` ile talep açar; talep
  `account_deletion_requests` tablosunda izlenir.
- Owner işleme RPC'si talebi sonuçlandırır; ilişkili kayıtlar cascade veya
  anonimleştirme ile kaldırılır.
- Sağlık rızası geri çekildiğinde yeni bir `consents` satırı (`accepted=false`)
  yazılır; `has_current_health_consent` en güncel kararı okur.
- AI izni geri çekildiğinde `ai_transfer_permissions.accepted=false` olur ve
  edge function 403 döner.
- Silme sonrası yedek kopyaları için ayrı saklama prosedürü gerekir.

## 6. Hukuk incelemesi kontrol listesi

- [ ] Aydınlatma metni canlı URL'de ve uygulama içinde erişilebilir.
- [ ] Sağlık verisi için açık rıza metni ve geri çekme yolu onaylandı.
- [ ] AI yurt dışı aktarımı için ayrı açık rıza ve sağlayıcı bilgisi onaylandı.
- [ ] Küçükler için veli doğrulama ve rıza akışı onaylandı.
- [ ] Saklama/imha süreleri ve yedek prosedürü onaylandı.
- [ ] Veri işleyen sözleşmeleri imzalandı.
- [ ] Başvuru ve ihlal bildirim süreçleri yazılı hale getirildi.
- [ ] Mağaza gizlilik etiketleri ve App Privacy formu bu metinlerle uyumlu.
- [ ] Hukukçu onayı tarih ve sürüm olarak kaydedildi.

Bu maddeler tamamlanana kadar ürün "KVKK uyumlu" veya "hukuken onaylı" olarak
sunulmamalıdır.
