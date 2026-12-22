# H2HFITNESS güvenlik denetimi — 21 Aralık 2026

Bu belge bir hukuk görüşü veya uygunluk onayı değildir. Yalnızca teknik
inceleme, düzeltme ve test kanıtlarını kaydeder. Canlı Supabase projesine
hiçbir değişiklik uygulanmamıştır.

## Kapsam ve yöntem

- `supabase/migrations/` altındaki tüm migration'lar ve `supabase/functions/`
  altındaki dört edge function incelendi.
- Yerel PostgreSQL 17 üzerinde `auth.uid()`, `auth.role()`, `anon`,
  `authenticated`, `service_role` ve `authenticator` davranışını taklit eden bir
  harness ile tüm migration'lar sıfırdan uygulandı.
- Fonksiyon yetkileri, tablo kolon yetkileri, RLS politikaları ve
  `SECURITY DEFINER` gövdeleri üretilen kataloglardan denetlendi.
- Altı psql test dosyası temiz veritabanında çalıştırıldı. Flutter analizi ve
  testleri yerelde çalıştırıldı.

## Bulgular ve düzeltmeler

### 1. Kritik — Push token devralma (düzeltildi)

`public.register_push_device(text,text)` yalnızca token ve platform alıyordu.
Oturum açmış herhangi bir hesap, başka bir üyenin FCM token'ını bilirse bu
token'ı kendi hesabına bağlayabiliyor ve o üyenin bildirimlerini alabiliyordu.

Kanıt: eski fonksiyon gövdesi `auth.uid()` ile gelen çağıranı token'ın yeni
sahibi yapıyordu; cihaz kimliği veya sahiplik kontrolü yoktu.

Düzeltme: `20261221180000_push_delivery_hardening.sql`

- `push_devices.device_id` eklendi, `[A-Za-z0-9_-]{16,128}` ve tekil indeks.
- İki argümanlı aşırı yükleme kaldırıldı; üç argümanlı fonksiyon zorunlu.
- Farklı hesap aynı token'ı farklı `device_id` ile devralmaya çalışırsa
  `42501` hatası verilir. Aynı kurulumun hesap değiştirmesi ve 30 günden eski
  bayat satırların devralınması serbesttir.
- Aynı kurulumun eski token satırı temizlenir.

Test: `supabase/tests/push_delivery_security_test.sql` — token devralma reddi,
aynı kurulumda hesap değişimi, kısa token/platform/device reddi, istemcinin
doğrudan tablo yazamaması ve başka hesabın cihaz satırlarını görememesi.

### 2. Yüksek — AI bütçe fonksiyonu yoktu (düzeltildi)

`meal-analysis`, `sports-assistant` ve `owner-assistant` her istekte
`public.reserve_ai_request(actor_id)` çağırıyordu, ancak bu fonksiyon hiçbir
migration'da tanımlı değildi. Sonuç: tüm AI istekleri 503 ile fail-closed
oluyordu ve kişi başı maliyet sınırı yoktu.

Kanıt: `to_regprocedure('public.reserve_ai_request(uuid)')` sonucu `NULL`;
repoda yalnızca üç çağrı noktası var.

Düzeltme: `20261221181000_ai_budget_and_minor_safety.sql`

- `ai_request_budget` tablosu (RLS açık, istemciye sıfır yetki).
- `reserve_ai_request(target_user, hourly_limit)`; varsayılan saatlik 30,
  üst sınır 120, pencere 1 saat. Yalnızca `service_role` çalıştırabilir.
- Fonksiyon yoksa AI'ın fail-closed kalması korunur; artık fonksiyon var ve
  bütçe aşımı `false` döner.

Test: `supabase/tests/ai_and_minor_safety_test.sql` — istemci çağrısının
reddi, limit içi/limit aşımı, pencere sıfırlanması ve tablo okuma reddi.

### 3. Yüksek — Doğrulanmış küçükler için rıza kaçağı (düzeltildi)

`set_ai_transfer_permission` ve `accept_member_nutrition_consent` yaş
kontrolü yapmıyordu. Velisi tarafından doğrulanmış bir küçük, AI veri aktarımı
ve isteğe bağlı sağlık işleme rızası verebiliyordu. `sports-assistant` da
`guardian_review_recorded` durumunu kabul ediyordu; `meal-analysis` ise yalnızca
yetişkin kabul ediyordu.

Düzeltme:

- `h2h_audit_private.is_verified_adult` / `is_verified_minor` yardımcıları.
- `has_current_health_consent`: doğrulanmış küçük için her zaman `false`.
- `set_ai_transfer_permission`: `accepted=true` için doğrulanmış yetişkin şartı.
- `accept_member_nutrition_consent`: doğrulanmış yetişkin şartı.
- `complete_member_onboarding`: `p_health_consent=true` için doğrulanmış yetişkin şartı; küçük/doğrulanmamış üye sağlık rızası olmadan onboarding'i tamamlayabilir.
- `sports-assistant`: yalnızca `adult_review_recorded`.
- `is_verified_adult`: ilgisiz üyelerin başka üyenin yaş durumunu okuması
  engellendi; owner ve aktif ataması olan personel okuyabilir.

Test: `ai_and_minor_safety_test.sql` — küçük AI rızası reddi, küçük sağlık
rızasının saklı kabul satırına rağmen kapalı kalması, küçük/doğrulanmamış
onboarding sağlık rızası reddi, küçük rızasız onboarding, yetişkin sağlık
yanıtının saklanması, owner'ın küçük sağlık rızasını görememesi ve yaş durumu
sorgusunun yetkisiz üyeye kapalı olması.

### 4. Yüksek — Eşzamanlı push teslimatında çift gönderim (düzeltildi)

`push-delivery` gönderilmemiş satırları kilitlemeden okuyordu. Aynı dakikada
çalışan iki cron, aynı satırları okuyup aynı bildirimi iki kez gönderebiliyordu.
Ayrıca kalıcı hatalar sonsuza kadar yeniden deneniyordu.

Düzeltme:

- `notification_outbox.claimed_at`, `dispatch_attempts`, `last_error`,
  `exhausted_at`.
- `claim_due_notifications(limit)`: `FOR UPDATE SKIP LOCKED`, 5 dakikadan eski
  talepleri geri alır, 8 denemeden sonra satırı tüketilmiş sayar. Yalnızca
  `service_role`.
- Edge function artık satırları bu RPC ile sahipleniyor; başarıda `sent_at`,
  geçici hatada `claimed_at=null` + `last_error`, 8. denemede `exhausted_at`.
- FCM hata gövdesi ve token asla `last_error` içine yazılmaz; yalnızca durum
  kodu ve `errorCode` saklanır.
- `pg_cron`, `pg_net` ve Vault sırları varsa dakikalık `h2h-push-delivery`
  görevi kurulur; yoksa migration yalnızca uyarı verir.

Test: `push_delivery_security_test.sql` — ikinci talebin aynı satırları
sahiplenmemesi, tüketilmiş satırın tekrar sahiplenilmemesi ve istemcinin
`claim_due_notifications` çalıştıramaması.

### 5. Orta — Bildirime tıklama yanlış yönlendiriyordu (düzeltildi)

Push tıklaması yalnızca bildirim kutusunu açıyor, `notification_id` taşınmıyor
ve tekrar teslim edilen mesajlar ayıklanmıyordu. Ön plandaki mesaj ile
arka plandaki tıklama aynı mesajı iki kez açabiliyordu.

Düzeltme:

- `push_click_router.dart`: imzalı oturum kontrolü, UUID doğrulaması, mesaj
  kimliği ve `notification_id` ile tekilleştirme, sınırlı bellek.
- `push_navigation.dart`: ön plan, arka plan ve soğuk başlangıç aynı yönlendiriciyi
  kullanır.
- `NotificationInboxScreen(initialNotificationId:)`: açılan bildirimi sessizce
  okundu işaretler.

Test: `mobile/test/push_click_router_test.dart` — oturum kapalıyken yok sayma,
geçerli/bozuk kimlik, tekrar teslim ve bellek sınırı.

### 6. Orta — Test harness'ı gerçek JWT davranışını taklit etmiyordu (düzeltildi)

`auth.uid()` Supabase'de `request.jwt.claims` JSON'unu okur. Mevcut
`pt_assignment_privacy_test.sql` ve `strength_league_privacy_test.sql` yalnızca
`request.jwt.claim.sub` ayarlıyordu. Bu yüzden testler yerel harness'ta yanlış
nedenle başarısız oluyordu; uygulamada kanıtlı bir yetki açığı değildi.

Düzeltme: tüm rol değiştiren testler hem eski `request.jwt.claim.sub` hem de
`request.jwt.claims` JSON'unu ayarlar. Temiz veritabanında altı test dosyası da
geçer.

### 7. Bilgi — Geniş görünen ama kasıtlı politikalar

`exercises`, `gym_settings` ve `membership_packages` üzerinde `true` koşullu
okuma politikaları vardır. `anon` yalnızca `exercises` tablosunu okuyabilir;
diğer ikisi `authenticated` ile sınırlıdır. Salonun tek şubesi ve herkese açık
egzersiz kataloğu dikkate alındığında bu politikalar bilinçli kabul edildi.
Yine de `gym_settings` ileride şube bazlı ayrılırsa politika daraltılmalıdır.

### 8. Bilgi — SECURITY DEFINER envanteri

Public şemada 72 `SECURITY DEFINER` fonksiyon denetlendi. Veri döndüren
fonksiyonların çağıran/rol kontrolü, `search_path=''` ayarı ve istemci
yetkileri kontrol edildi. `reserve_ai_request` ve `claim_due_notifications`
dışında yeni bir istemci yetkisi açılmadı.

## Doğrulama çıktıları

Temiz veritabanı (`gymclean`, harness + tüm migration'lar):

```
ai_and_minor_safety_test.sql      PASS
pt_assignment_privacy_test.sql    PASS
push_delivery_security_test.sql   PASS
rls_role_matrix_test.sql          PASS
security_boundary_smoke.sql       PASS
strength_league_privacy_test.sql  PASS
```

Flutter:

```
flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings
  123 issues found (0 error, 0 warning; pre-existing infos)
flutter test --no-pub
  82 tests passed
```

Android release derlemesi (yerel test keystore'u ile):

```
flutter build appbundle --release --no-pub
  ✓ Built build/app/outputs/bundle/release/app-release.aab (63.4MB)
jarsigner -verify app-release.aab
  exit 0
```

## Doğrulanmayanlar ve kalan riskler

- Canlı Supabase projesine migration uygulanmadı. Üretimde önce yedek, sonra
  `supabase db push` ve `security-sql-tests` iş akışı çalıştırılmalıdır.
- Gerçek FCM/APNs teslimatı test edilmedi; Firebase kimlik bilgileri bu ortamda
  yok. Doğrulama SQL ve birim düzeyindedir.
- İmzalı Android AAB yerel test keystore'u ile üretildi ve imzası doğrulandı.
  Üretim keystore'u ve Play yüklemesi dışarıdan gerekir. iOS IPA bu Linux
  ortamında üretilemez; macOS runner ve Apple sertifikaları gerekir.
- `device_id` istemci tarafından üretilir ve uygulama deposunda tutulur. Token
  devralma eşiğini yükseltir; cihaz bütünlüğü için Play Integrity / App Attest
  gelecekte eklenmelidir.
- AI bütçesi kullanıcı başına saatliktir. Sağlayıcı tarafında aylık kota ve
  maliyet uyarısı ayrıca yapılandırılmalıdır.
- Onboarding sağlık rızası artık doğrulanmış yetişkin şartına bağlı. Bu
  değişiklik geçmişte oluşmuş küçük sağlık rızası satırlarını silmez;
  `has_current_health_consent` küçükler için kapalı döner, ancak geçmiş
  kayıtlar için ayrı veri incelemesi/temizliği yapılmalıdır.
- `exhausted_at` olan bildirimler `admin-web` bildirimler ekranında "Denemeler
  tükendi" durumuyla gösterilir ve okunmamış tüm tükenen bildirimler owner
  tarafından `owner_retry_notice` ile yeniden kuyruğa alınabilir. Mobil owner
  arayüzünde henüz ayrı bir retry ekranı yoktur.
- Admin panel GitHub Pages'te yayında. GitHub Pages `_headers` dosyasını
  uygulamadığı için `X-Frame-Options`/CSP yanıt başlıkları yok; HTML'e
  `noindex`, `no-referrer` ve frame-busting eklendi. Cloudflare Pages'e
  geçildiğinde tam güvenlik başlıkları geri gelir.
- GitHub Pages proje siteleri `flee2727.github.io` origin'ini paylaşır.
  Aynı kullanıcı altındaki başka bir Pages sitesi, admin panelin
  `localStorage` oturumunu okuyabilir. Cloudflare Pages özel origin
  sağladığı için tercih edilmelidir.
- Hukuki metinler, açık rıza, veri işleyen sözleşmeleri ve saklama süreleri
  hukuk incelemesi gerektirir. Bu belge onay yerine geçmez.
