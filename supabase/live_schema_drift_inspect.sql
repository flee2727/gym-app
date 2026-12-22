-- Read-only pre-flight inspection for the live schema drift fixed by
-- 20261222090000_live_schema_drift_compatibility.sql.
--
-- Run with an authorized read-only connection (for example the Supabase SQL
-- editor or `psql "$SUPABASE_DB_URL" -f supabase/live_schema_drift_inspect.sql`).
-- It returns metadata and counts only; it never prints tokens, emails or
-- health data and it changes nothing.

-- 1. Column shapes of the three drifted objects.
select table_name, ordinal_position, column_name, data_type, is_nullable, column_default
from information_schema.columns
where table_schema = 'public'
  and table_name in ('ai_request_budget', 'notification_outbox', 'push_devices')
order by table_name, ordinal_position;

-- 2. Constraints, indexes and RLS state.
select c.relname as table_name, con.conname, pg_get_constraintdef(con.oid) as definition
from pg_constraint con
join pg_class c on c.oid = con.conrelid
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and c.relname in ('ai_request_budget', 'notification_outbox', 'push_devices')
order by c.relname, con.conname;

select tablename, indexname, indexdef
from pg_indexes
where schemaname = 'public'
  and tablename in ('ai_request_budget', 'notification_outbox', 'push_devices')
order by tablename, indexname;

select c.relname as table_name, c.relrowsecurity
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and c.relname in ('ai_request_budget', 'notification_outbox', 'push_devices')
order by c.relname;

-- 3. RPC contracts the edge functions and clients call.
select n.nspname as schema_name,
       p.proname,
       pg_get_function_identity_arguments(p.oid) as arguments,
       pg_get_function_arguments(p.oid) as full_arguments,
       p.prosecdef as security_definer,
       array_to_string(p.proacl, ',') as acl
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where (n.nspname = 'public' and p.proname in (
         'reserve_ai_request',
         'claim_due_notifications',
         'register_push_device',
         'unregister_push_device'
       ))
   or (n.nspname = 'h2h_audit_private' and p.proname in (
         'is_verified_adult',
         'is_verified_minor'
       ))
order by n.nspname, p.proname, arguments;

-- 4. Applied migration history for the drifted versions.
select version, name
from supabase_migrations.schema_migrations
where version in (
  '202612160011', '202612190007', '202612200010', '202612200011',
  '20261221180000', '20261221181000', '20261222090000'
)
order by version;

-- 5. Counts only. No token, email or health values.
select 'ai_request_budget_rows' as metric, count(*)::text as value
from public.ai_request_budget
union all
select 'ai_request_budget_unmappable_buckets',
       count(*)::text
from public.ai_request_budget b
where to_jsonb(b) ->> 'bucket' is not null
  and not exists (
    select 1 from public.profiles p
    where p.id = nullif(
      substring(to_jsonb(b) ->> 'bucket'
        from '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}'),
      ''
    )::uuid
  )
union all
select 'notification_outbox_pending', count(*)::text
from public.notification_outbox where sent_at is null
union all
select 'notification_outbox_sent', count(*)::text
from public.notification_outbox where sent_at is not null
union all
select 'push_devices_missing_device_id', count(*)::text
from public.push_devices d
where to_jsonb(d) ->> 'device_id' is null;
