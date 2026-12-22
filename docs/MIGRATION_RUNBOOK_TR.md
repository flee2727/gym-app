# Migration Uygulama ve Geri Alma Rehberi

Bu rehber 2026-12-20 tarihli kritik/yüksek öncelikli düzeltme migration'ları içindir.

## 2026-12-22 canlı şema uyumluluk migration'ı

`20261222090000_live_schema_drift_compatibility.sql` canlıda doğrulanan üç
sapmayı ileriye dönük olarak onarır:

- `ai_request_budget(bucket, window_start, used)` kanonik
  `(user_id, window_started_at, request_count, updated_at)` şekline taşınır.
  Kullanılan sayaçlar korunur; profile eşlenemeyen eski satırlar silinmez,
  `public.ai_request_budget_legacy_archive` tablosuna arşivlenir.
- `notification_outbox` için `claimed_at`, `dispatch_attempts`, `last_error`,
  `exhausted_at` geri getirilir. Mevcut satırlar `dispatch_attempts = 0` ile
  başlar.
- `push_devices.device_id` geri getirilir. Eski satırlara sahte cihaz kimliği
  yazılmaz; `device_id` null kalır ve ilk gerçek kayıtta cihaz tarafından
  doldurulur.

Migration ayrıca `reserve_ai_request` parametresini edge function'ların
kullandığı `actor_id` adına getirir, yaş/rıza kapılarını yeniden kurar ve
pg_cron/pg_net/Vault hazırsa push cron görevini planlar.

### Ön kontrol

```bash
# Yedek alınmadan devam etmeyin.
pg_dump "$SUPABASE_DB_URL" -Fc -f h2h-before-20261222090000.dump

# Salt okunur drift envanteri (token/e-posta/sağlık değeri yazdırmaz).
psql "$SUPABASE_DB_URL" -v ON_ERROR_STOP=1 -f supabase/live_schema_drift_inspect.sql
```

Beklenen ön kontrol sonucu: `ai_request_budget` içinde `bucket`,
`window_start`, `used` kolonları; `notification_outbox` içinde retry
kolonlarının olmaması; `push_devices` içinde `device_id` olmaması.

### Uygulama

```bash
supabase link --project-ref <PROJECT_REF>
supabase db push
# veya tek dosya:
psql "$SUPABASE_DB_URL" -v ON_ERROR_STOP=1 \
  -f supabase/migrations/20261222090000_live_schema_drift_compatibility.sql
```

Migration transaction içindedir. Herhangi bir doğrulama başarısız olursa
tümü geri alınır ve hiçbir sayaç kaybolmaz.

### Uygulama sonrası kontroller

```sql
-- Kanonik şekil
select column_name, data_type, is_nullable, column_default
from information_schema.columns
where table_schema='public' and table_name='ai_request_budget'
order by ordinal_position;

-- Sayaç korunumu ve arşiv
select count(*) from public.ai_request_budget;
select count(*), min(reason), max(reason)
from public.ai_request_budget_legacy_archive;

-- Push telemetrisi
select column_name from information_schema.columns
where table_schema='public' and table_name='notification_outbox'
  and column_name in ('claimed_at','dispatch_attempts','last_error','exhausted_at');

-- RPC sözleşmeleri
select p.proname, pg_get_function_arguments(p.oid)
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where n.nspname='public'
  and p.proname in ('reserve_ai_request','claim_due_notifications','register_push_device');
```

Ardından `supabase/tests/security_boundary_smoke.sql`,
`supabase/tests/push_delivery_security_test.sql`,
`supabase/tests/ai_and_minor_safety_test.sql` ve
`supabase/tests/live_schema_drift_upgrade_test.sql` çalıştırılmalıdır.

### Veri koruma ve geri dönüş

- Migration geri alma (down) dosyası üretmez; ileriye dönük onarım politikası
  gereği eski migration dosyaları değiştirilmez.
- Tek geri dönüş yolu, uygulama öncesi alınan `pg_dump` yedeğidir. Yedek geri
  yüklenirse `supabase_migrations.schema_migrations` içindeki
  `20261222090000` kaydı da geri gelir; yeniden uygulamadan önce kontrol edin.
- `ai_request_budget_legacy_archive` yalnızca eşlenemeyen eski satırları tutar.
  RLS açıktır, `anon`/`authenticated` erişimi yoktur. Kayıtlar elle
  incelendikten sonra saklama politikasına göre silinebilir.
- Eşlenen satırlarda `used` sayaçları toplanarak korunur; aynı kullanıcı için
  birden fazla eski bucket varsa muhafazakâr (daha kısıtlayıcı) toplam alınır.
- Push token'ları ve FCM yanıt gövdeleri hiçbir aşamada loglanmaz.

## Uygulanacak migration'lar

Sırayla uygulanmalıdır:

1. `202612200007_fix_member_nutrition_rls.sql`
2. `202612200008_age_review_sets_birth_date.sql`
3. `202612200009_reception_freeze_visibility.sql`
4. `202612200010_notification_admin_access.sql`
5. `202612200011_push_device_registration_rpcs.sql`
6. `202612200012_notification_status_sent.sql`

## Ön koşullar

- Veritabanı yedeği alınmış olmalı.
- `supabase/migrations` içindeki tüm migration'lar temiz bir test veritabanında bir kez çalıştırılmış olmalı.
- `supabase/tests/security_boundary_smoke.sql` test veritabanında başarıyla geçmiş olmalı.
- Mobil uygulama sürümü, push RPC'lerini kullanan sürümden eski olmamalı.

## Uygulama

Supabase CLI ile:

```bash
supabase link --project-ref <PROJECT_REF>
supabase db push
```

SQL olarak doğrudan uygulanacaksa migration'lar yukarıdaki sırayla çalıştırılmalıdır:

```bash
psql "$SUPABASE_DB_URL" -v ON_ERROR_STOP=1 -f supabase/migrations/202612200007_fix_member_nutrition_rls.sql
psql "$SUPABASE_DB_URL" -v ON_ERROR_STOP=1 -f supabase/migrations/202612200008_age_review_sets_birth_date.sql
psql "$SUPABASE_DB_URL" -v ON_ERROR_STOP=1 -f supabase/migrations/202612200009_reception_freeze_visibility.sql
psql "$SUPABASE_DB_URL" -v ON_ERROR_STOP=1 -f supabase/migrations/202612200010_notification_admin_access.sql
psql "$SUPABASE_DB_URL" -v ON_ERROR_STOP=1 -f supabase/migrations/202612200011_push_device_registration_rpcs.sql
psql "$SUPABASE_DB_URL" -v ON_ERROR_STOP=1 -f supabase/migrations/202612200012_notification_status_sent.sql
```

## Uygulama sonrası kontroller

```bash
psql "$SUPABASE_DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/security_boundary_smoke.sql
```

Ek kontroller:

```sql
-- Üye beslenme politikaları
select policyname, cmd, qual
from pg_policies
where schemaname = 'public'
  and tablename in ('meals', 'water_logs', 'nutrition_plans', 'meal_analyses');

-- Push RPC'leri
select proname, prosecdef
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and proname in ('register_push_device', 'unregister_push_device');

-- Bildirim durumu RPC'si
select proname, prosecdef
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and proname = 'owner_notification_status';
```

Mobil uygulamada manuel kontroller:

- Üye beslenme ekranı açılıyor mu?
- Resepsiyon onaylı dondurmayı görüyor mu?
- Owner, üye için yaş doğrulamasını kaydedebiliyor mu?
- Admin panelde bildirim gönderilince durum “Gönderildi” oluyor mu?
- Farklı hesapla giriş yapınca push bildirimi doğru kullanıcıya gidiyor mu?

## Geri alma

Migration'lar geri alınırken önce uygulamayı eski sürüme döndürmeyin; push RPC'leri kaldırılırsa eski istemci hata verir.

Geri alma yönü:

1. `202612200012_notification_status_sent.sql`
   - `owner_notification_status` eski imzaya döndürülür.
2. `202612200011_push_device_registration_rpcs.sql`
   - Mobil uygulama eski doğrudan yazma sürümüne döndürülmeden RPC'ler kaldırılmamalı.
3. `202612200010_notification_admin_access.sql`
   - `priority` kolonu ve owner politikaları kaldırılır.
4. `202612200009_reception_freeze_visibility.sql`
   - `freeze_read_reception` politikası kaldırılır.
5. `202612200008_age_review_sets_birth_date.sql`
   - Fonksiyon önceki sürümüne döndürülür.
6. `202612200007_fix_member_nutrition_rls.sql`
   - Politikalar önceki sürümüne döndürülür.

Geri alma öncesi mevcut politika ve fonksiyon tanımlarını `pg_get_functiondef` ve `pg_policies` ile kaydedin.

## Notlar

- `202612200011` sonrası `push_devices` tablosuna istemciden doğrudan yazma kapalıdır. Mobil uygulama mutlaka `register_push_device` / `unregister_push_device` RPC'lerini kullanmalıdır.
- `202612200012` yalnızca `sent_at` alanını kullanır; FCM teslimat başarısızlık telemetrisi henüz kalıcı değildir.
- Supabase Dashboard'da `h2hfitness://login-callback/` redirect URL'i tanımlı olmalıdır.
