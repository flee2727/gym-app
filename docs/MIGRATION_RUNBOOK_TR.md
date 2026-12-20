# Migration Uygulama ve Geri Alma Rehberi

Bu rehber 2026-12-20 tarihli kritik/yüksek öncelikli düzeltme migration'ları içindir.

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
