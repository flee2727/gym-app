-- Disposable database only.
--
-- Simulates the schema drift verified in the live project on top of a fully
-- migrated database, then applies the forward-only compatibility migration and
-- proves that:
--   * consumed AI budget counters survive the (bucket, window_start, used)
--     -> (user_id, window_started_at, request_count, updated_at) rebuild;
--   * unmappable legacy budget rows are archived instead of deleted;
--   * notification_outbox rows survive the retry-column restore;
--   * push_devices rows survive the device_id restore;
--   * the reconciled schema is byte-for-byte equivalent (columns, constraints,
--     indexes, policies, grants, function definitions) to a clean install;
--   * service-role-only, push takeover and adult/consent boundaries still hold.
\set ON_ERROR_STOP on

create temp table shape_snapshot (
  snapshot text not null,
  kind text not null,
  digest text,
  primary key (snapshot, kind)
);

create or replace function pg_temp.capture_shape(p_snapshot text)
returns void
language plpgsql
as $$
begin
  delete from shape_snapshot where snapshot = p_snapshot;

  insert into shape_snapshot(snapshot, kind, digest)
  select p_snapshot, 'ai_request_budget.columns',
         md5(coalesce(string_agg(
           column_name || '|' || data_type || '|' || is_nullable || '|' ||
           coalesce(column_default, '') || '|' || position,
           ',' order by position), ''))
  from (
    select column_name, data_type, is_nullable, column_default,
           row_number() over (order by ordinal_position) as position
    from information_schema.columns
    where table_schema = 'public' and table_name = 'ai_request_budget'
  ) columns_by_position;

  insert into shape_snapshot(snapshot, kind, digest)
  select p_snapshot, 'ai_request_budget.constraints',
         md5(coalesce(string_agg(conname || '|' || pg_get_constraintdef(oid), ',' order by conname), ''))
  from pg_constraint
  where conrelid = 'public.ai_request_budget'::regclass;

  insert into shape_snapshot(snapshot, kind, digest)
  select p_snapshot, 'ai_request_budget.indexes',
         md5(coalesce(string_agg(indexname || '|' || indexdef, ',' order by indexname), ''))
  from pg_indexes
  where schemaname = 'public' and tablename = 'ai_request_budget';

  insert into shape_snapshot(snapshot, kind, digest)
  select p_snapshot, 'ai_request_budget.policies',
         md5(coalesce(string_agg(
           policyname || '|' || cmd || '|' || coalesce(qual, '') || '|' ||
           coalesce(with_check, '') || '|' || array_to_string(roles, ','),
           ',' order by policyname), ''))
  from pg_policies
  where schemaname = 'public' and tablename = 'ai_request_budget';

  insert into shape_snapshot(snapshot, kind, digest)
  select p_snapshot, 'ai_request_budget.privileges',
         md5(coalesce(string_agg(grantee || '|' || privilege_type, ',' order by grantee, privilege_type), ''))
  from information_schema.role_table_grants
  where table_schema = 'public' and table_name = 'ai_request_budget'
    and grantee in ('anon', 'authenticated', 'service_role');

  insert into shape_snapshot(snapshot, kind, digest)
  select p_snapshot, 'ai_request_budget.rls',
         (select relrowsecurity::text from pg_class where oid = 'public.ai_request_budget'::regclass);

  insert into shape_snapshot(snapshot, kind, digest)
  select p_snapshot, 'notification_outbox.columns',
         md5(coalesce(string_agg(
           column_name || '|' || data_type || '|' || is_nullable || '|' ||
           coalesce(column_default, '') || '|' || position,
           ',' order by position), ''))
  from (
    select column_name, data_type, is_nullable, column_default,
           row_number() over (order by ordinal_position) as position
    from information_schema.columns
    where table_schema = 'public' and table_name = 'notification_outbox'
  ) columns_by_position;

  insert into shape_snapshot(snapshot, kind, digest)
  select p_snapshot, 'notification_outbox.constraints',
         md5(coalesce(string_agg(conname || '|' || pg_get_constraintdef(oid), ',' order by conname), ''))
  from pg_constraint
  where conrelid = 'public.notification_outbox'::regclass;

  insert into shape_snapshot(snapshot, kind, digest)
  select p_snapshot, 'notification_outbox.indexes',
         md5(coalesce(string_agg(indexname || '|' || indexdef, ',' order by indexname), ''))
  from pg_indexes
  where schemaname = 'public' and tablename = 'notification_outbox';

  insert into shape_snapshot(snapshot, kind, digest)
  select p_snapshot, 'notification_outbox.policies',
         md5(coalesce(string_agg(
           policyname || '|' || cmd || '|' || coalesce(qual, '') || '|' ||
           coalesce(with_check, '') || '|' || array_to_string(roles, ','),
           ',' order by policyname), ''))
  from pg_policies
  where schemaname = 'public' and tablename = 'notification_outbox';

  insert into shape_snapshot(snapshot, kind, digest)
  select p_snapshot, 'notification_outbox.privileges',
         md5(coalesce(string_agg(grantee || '|' || privilege_type, ',' order by grantee, privilege_type), ''))
  from information_schema.role_table_grants
  where table_schema = 'public' and table_name = 'notification_outbox'
    and grantee in ('anon', 'authenticated', 'service_role');

  insert into shape_snapshot(snapshot, kind, digest)
  select p_snapshot, 'notification_outbox.rls',
         (select relrowsecurity::text from pg_class where oid = 'public.notification_outbox'::regclass);

  insert into shape_snapshot(snapshot, kind, digest)
  select p_snapshot, 'push_devices.columns',
         md5(coalesce(string_agg(
           column_name || '|' || data_type || '|' || is_nullable || '|' ||
           coalesce(column_default, '') || '|' || position,
           ',' order by position), ''))
  from (
    select column_name, data_type, is_nullable, column_default,
           row_number() over (order by ordinal_position) as position
    from information_schema.columns
    where table_schema = 'public' and table_name = 'push_devices'
  ) columns_by_position;

  insert into shape_snapshot(snapshot, kind, digest)
  select p_snapshot, 'push_devices.constraints',
         md5(coalesce(string_agg(conname || '|' || pg_get_constraintdef(oid), ',' order by conname), ''))
  from pg_constraint
  where conrelid = 'public.push_devices'::regclass;

  insert into shape_snapshot(snapshot, kind, digest)
  select p_snapshot, 'push_devices.indexes',
         md5(coalesce(string_agg(indexname || '|' || indexdef, ',' order by indexname), ''))
  from pg_indexes
  where schemaname = 'public' and tablename = 'push_devices';

  insert into shape_snapshot(snapshot, kind, digest)
  select p_snapshot, 'push_devices.policies',
         md5(coalesce(string_agg(
           policyname || '|' || cmd || '|' || coalesce(qual, '') || '|' ||
           coalesce(with_check, '') || '|' || array_to_string(roles, ','),
           ',' order by policyname), ''))
  from pg_policies
  where schemaname = 'public' and tablename = 'push_devices';

  insert into shape_snapshot(snapshot, kind, digest)
  select p_snapshot, 'push_devices.privileges',
         md5(coalesce(string_agg(grantee || '|' || privilege_type, ',' order by grantee, privilege_type), ''))
  from information_schema.role_table_grants
  where table_schema = 'public' and table_name = 'push_devices'
    and grantee in ('anon', 'authenticated', 'service_role');

  insert into shape_snapshot(snapshot, kind, digest)
  select p_snapshot, 'push_devices.rls',
         (select relrowsecurity::text from pg_class where oid = 'public.push_devices'::regclass);

  insert into shape_snapshot(snapshot, kind, digest)
  select p_snapshot, 'rpc_contracts',
         md5(coalesce(string_agg(
           n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')' ||
           '|' || p.prosecdef::text ||
           '|' || coalesce(array_to_string(p.proargnames, ','), '') ||
           '|' || coalesce(array_to_string(p.proconfig, ','), '') ||
           '|' || coalesce(array_to_string(p.proacl, ','), '') ||
           '|' || md5(p.prosrc),
           ';' order by n.nspname, p.proname, pg_get_function_identity_arguments(p.oid)), ''))
  from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
  where (n.nspname = 'public' and p.proname in (
           'reserve_ai_request',
           'claim_due_notifications',
           'register_push_device',
           'unregister_push_device',
           'member_mark_notification_read',
           'owner_notification_status',
           'owner_retry_notice',
           'has_current_health_consent',
           'is_verified_adult',
           'set_ai_transfer_permission',
           'accept_member_nutrition_consent'
         ))
     or (n.nspname = 'h2h_audit_private' and p.proname in (
           'is_verified_adult',
           'is_verified_minor'
         ));
end;
$$;

select pg_temp.capture_shape('canonical');

-- ---------------------------------------------------------------------------
-- Synthetic live schema: legacy ai_request_budget, outbox without retry
-- telemetry, push_devices without device_id. Data is added before the drift
-- where possible so the upgrade has to carry it over.
-- ---------------------------------------------------------------------------
begin;

insert into auth.users(id, email, raw_user_meta_data) values
  ('00000000-0000-4000-8400-000000000001', 'drift-adult@example.invalid', '{}'),
  ('00000000-0000-4000-8400-000000000002', 'drift-minor@example.invalid', '{}'),
  ('00000000-0000-4000-8400-000000000003', 'drift-other@example.invalid', '{}');

update public.profiles
   set birth_date = (current_date - interval '30 years')::date
 where id = '00000000-0000-4000-8400-000000000001';
update public.profiles
   set birth_date = (current_date - interval '15 years')::date
 where id = '00000000-0000-4000-8400-000000000002';
update public.profiles
   set birth_date = (current_date - interval '30 years')::date,
       role = 'owner'::public.app_role
 where id = '00000000-0000-4000-8400-000000000003';

insert into public.age_verification(user_id, verified_birth_date, verified_by)
values ('00000000-0000-4000-8400-000000000001',
        (current_date - interval '30 years')::date,
        '00000000-0000-4000-8400-000000000001');
insert into public.age_verification(user_id, verified_birth_date, verified_by, guardian_verified_at)
values ('00000000-0000-4000-8400-000000000002',
        (current_date - interval '15 years')::date,
        '00000000-0000-4000-8400-000000000001',
        now());
insert into public.consents(member_id, consent_kind, version, accepted, accepted_at)
values ('00000000-0000-4000-8400-000000000002', 'health_data', 'v1.1', true, now());

insert into public.notification_outbox(recipient_id, event_type, title, body, dedupe_key, priority)
values
  ('00000000-0000-4000-8400-000000000001', 'drift-pending', 'Pending', 'Body',
   'drift-pending', 'urgent'),
  ('00000000-0000-4000-8400-000000000001', 'drift-sent', 'Sent', 'Body',
   'drift-sent', 'normal');
update public.notification_outbox
   set sent_at = now() - interval '5 minutes'
 where dedupe_key = 'drift-sent';
update public.notification_outbox
   set read_at = now() - interval '4 minutes'
 where dedupe_key = 'drift-sent';

insert into public.push_devices(user_id, token, platform)
values ('00000000-0000-4000-8400-000000000001',
        'fcm-token-drift-aaaaaaaaaaaaaaaaaaaaaaaa', 'android');

-- Replace the canonical budget table with the verified live shape and carry
-- two buckets for the same adult plus two unmappable rows.
drop table public.ai_request_budget;
create table public.ai_request_budget (
  bucket text primary key,
  window_start timestamptz not null default now(),
  used integer not null default 0 check (used >= 0)
);
alter table public.ai_request_budget enable row level security;
revoke all on public.ai_request_budget from public, anon, authenticated;
grant select, insert, update on public.ai_request_budget to service_role;

insert into public.ai_request_budget(bucket, window_start, used) values
  ('00000000-0000-4000-8400-000000000001', now() - interval '20 minutes', 7),
  ('ai:00000000-0000-4000-8400-000000000001:hourly', now() - interval '10 minutes', 2),
  ('00000000-0000-4000-8400-000000000099', now() - interval '10 minutes', 5),
  ('not-a-uuid-bucket', now() - interval '10 minutes', 3);

drop index if exists notification_outbox_claim_idx;
alter table public.notification_outbox
  drop column claimed_at,
  drop column dispatch_attempts,
  drop column last_error,
  drop column exhausted_at;

drop index if exists push_devices_device_id_key;
alter table public.push_devices drop column device_id;

-- Simulate the pre-hardening RPC surface: token-only registration, no claim
-- RPC, and the target_user budget parameter that the edge functions cannot call.
drop function if exists public.register_push_device(text, text, text);
drop function if exists public.register_push_device(text, text);
create function public.register_push_device(target_token text, target_platform text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := (select auth.uid());
begin
  if actor is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if target_token is null or length(target_token) not between 20 and 4096 then
    raise exception 'Invalid push token' using errcode = '22023';
  end if;
  if target_platform is null or target_platform not in ('android', 'ios') then
    raise exception 'Invalid push platform' using errcode = '22023';
  end if;
  if not exists (select 1 from public.profiles p where p.id = actor) then
    raise exception 'Profile required' using errcode = '42501';
  end if;

  delete from public.push_devices
  where token = target_token and user_id <> actor;

  insert into public.push_devices(user_id, token, platform, updated_at)
  values (actor, target_token, target_platform, now())
  on conflict (token) do update
    set user_id = excluded.user_id,
        platform = excluded.platform,
        updated_at = now();
end;
$$;
revoke all on function public.register_push_device(text, text) from public, anon;
grant execute on function public.register_push_device(text, text) to authenticated;

drop function if exists public.claim_due_notifications(integer);

drop function if exists public.reserve_ai_request(uuid, integer);
create function public.reserve_ai_request(target_user uuid, hourly_limit integer default 30)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  allowed boolean;
  safe_limit integer := greatest(1, least(coalesce(hourly_limit, 30), 120));
begin
  if (select auth.role()) is not null and (select auth.role()) <> 'service_role' then
    raise exception 'Service role required' using errcode = '42501';
  end if;
  if target_user is null
     or not exists (select 1 from public.profiles p where p.id = target_user) then
    raise exception 'Profile required' using errcode = '22023';
  end if;

  insert into public.ai_request_budget(user_id, window_started_at, request_count, updated_at)
  values (target_user, now(), 1, now())
  on conflict (user_id) do update
    set request_count = case
          when public.ai_request_budget.window_started_at < now() - interval '1 hour' then 1
          else public.ai_request_budget.request_count + 1
        end,
        window_started_at = case
          when public.ai_request_budget.window_started_at < now() - interval '1 hour' then now()
          else public.ai_request_budget.window_started_at
        end,
        updated_at = now()
  returning request_count <= safe_limit into allowed;

  return allowed;
end;
$$;
revoke all on function public.reserve_ai_request(uuid, integer) from public, anon, authenticated;
grant execute on function public.reserve_ai_request(uuid, integer) to service_role;

commit;

-- ---------------------------------------------------------------------------
-- Prove the drift is real: the repository RPCs are broken against it.
-- ---------------------------------------------------------------------------
do $$
declare
  adult_id uuid := '00000000-0000-4000-8400-000000000001';
  other_id uuid := '00000000-0000-4000-8400-000000000003';
  broken boolean := false;
  takeover_token text := 'fcm-token-drift-eeeeeeeeeeeeeeeeeeeeeeee';
begin
  if to_regprocedure('public.reserve_ai_request(uuid,integer)') is null then
    raise exception 'Legacy budget RPC is missing';
  end if;
  if to_regprocedure('public.reserve_ai_request(uuid)') is not null then
    raise exception 'Unexpected reserve_ai_request(uuid) overload in the legacy shape';
  end if;

  -- The edge functions call the RPC by the actor_id parameter name.
  perform set_config('request.jwt.claims', json_build_object('role', 'service_role')::text, true);
  set local role service_role;
  begin
    perform public.reserve_ai_request(actor_id => adult_id, hourly_limit => 10);
  exception when undefined_function then
    broken := true;
  end;
  reset role;
  if not broken then
    raise exception 'Legacy reserve_ai_request unexpectedly accepted actor_id';
  end if;

  -- The positional legacy call reaches the table and fails on the legacy shape.
  broken := false;
  perform set_config('request.jwt.claims', json_build_object('role', 'service_role')::text, true);
  set local role service_role;
  begin
    perform public.reserve_ai_request(adult_id, 10);
  exception when undefined_column then
    broken := true;
  end;
  reset role;
  if not broken then
    raise exception 'legacy ai_request_budget did not break reserve_ai_request';
  end if;

  if to_regprocedure('public.claim_due_notifications(integer)') is not null then
    raise exception 'claim_due_notifications should be absent in the legacy shape';
  end if;

  if to_regprocedure('public.register_push_device(text,text)') is null then
    raise exception 'token-only registration is missing from the legacy shape';
  end if;
  if to_regprocedure('public.register_push_device(text,text,text)') is not null then
    raise exception 'installation-bound registration should be absent in the legacy shape';
  end if;

  -- Reproduce the token takeover the legacy RPC allowed.
  perform set_config('request.jwt.claim.sub', adult_id::text, true);
  perform set_config('request.jwt.claims',
    json_build_object('sub', adult_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  perform public.register_push_device(takeover_token, 'android');
  reset role;

  perform set_config('request.jwt.claim.sub', other_id::text, true);
  perform set_config('request.jwt.claims',
    json_build_object('sub', other_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  perform public.register_push_device(takeover_token, 'android');
  reset role;

  if (select user_id from public.push_devices where token = takeover_token) is distinct from other_id then
    raise exception 'Legacy token takeover did not reproduce';
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- Apply the forward-only compatibility migration exactly as db push would.
-- ---------------------------------------------------------------------------
\ir ../migrations/20261222090000_live_schema_drift_compatibility.sql

select pg_temp.capture_shape('upgraded');

do $$
declare
  mismatch record;
begin
  for mismatch in
    select c.kind, c.digest as expected, u.digest as actual
    from shape_snapshot c
    join shape_snapshot u on u.kind = c.kind
    where c.snapshot = 'canonical'
      and u.snapshot = 'upgraded'
      and c.digest is distinct from u.digest
  loop
    raise exception 'Shape mismatch after upgrade for %: expected %, got %',
      mismatch.kind, mismatch.expected, mismatch.actual;
  end loop;

  if exists (
    select kind from shape_snapshot where snapshot = 'canonical'
    except
    select kind from shape_snapshot where snapshot = 'upgraded'
  ) or exists (
    select kind from shape_snapshot where snapshot = 'upgraded'
    except
    select kind from shape_snapshot where snapshot = 'canonical'
  ) then
    raise exception 'Shape snapshot keys differ after upgrade';
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- Data preservation.
-- ---------------------------------------------------------------------------
do $$
declare
  adult_id uuid := '00000000-0000-4000-8400-000000000001';
  minor_id uuid := '00000000-0000-4000-8400-000000000002';
  other_id uuid := '00000000-0000-4000-8400-000000000003';
  budget_row public.ai_request_budget%rowtype;
  allowed boolean;
  claimed integer;
  claimed_again integer;
  claimed_after_retry integer;
  retried integer;
  sent_id uuid;
  pending_id uuid;
  bound_user uuid;
  bound_device text;
begin
  select * into budget_row from public.ai_request_budget where user_id = adult_id;
  if budget_row.request_count <> 9 then
    raise exception 'AI budget counter was not preserved: expected 9, got %', budget_row.request_count;
  end if;
  if budget_row.window_started_at < now() - interval '11 minutes'
     or budget_row.window_started_at > now() - interval '9 minutes' then
    raise exception 'AI budget window start was not preserved';
  end if;
  if (select count(*) from public.ai_request_budget_legacy_archive) <> 2 then
    raise exception 'Unmappable legacy budget rows were not archived';
  end if;
  if not exists (
    select 1 from public.ai_request_budget_legacy_archive
    where reason = 'profile_not_found' and legacy_bucket like '%000000000099%'
  ) or not exists (
    select 1 from public.ai_request_budget_legacy_archive
    where reason = 'bucket_without_user_id' and legacy_bucket = 'not-a-uuid-bucket'
  ) then
    raise exception 'Archived legacy budget rows lost their reason or bucket';
  end if;

  if (select count(*) from public.notification_outbox where dedupe_key like 'drift-%') <> 2 then
    raise exception 'Outbox rows were not preserved';
  end if;
  if (select sent_at from public.notification_outbox where dedupe_key = 'drift-sent') is null then
    raise exception 'Outbox sent_at was not preserved';
  end if;
  if (select read_at from public.notification_outbox where dedupe_key = 'drift-sent') is null then
    raise exception 'Outbox read_at was not preserved';
  end if;
  if (select priority from public.notification_outbox where dedupe_key = 'drift-pending') <> 'urgent' then
    raise exception 'Outbox priority was not preserved';
  end if;
  if exists (
    select 1 from public.notification_outbox
    where dedupe_key like 'drift-%' and dispatch_attempts <> 0
  ) then
    raise exception 'Existing outbox rows did not start at dispatch_attempts = 0';
  end if;

  select user_id, device_id into bound_user, bound_device
  from public.push_devices
  where token = 'fcm-token-drift-aaaaaaaaaaaaaaaaaaaaaaaa';
  if bound_user is distinct from adult_id then
    raise exception 'Push device row was not preserved';
  end if;
  if bound_device is not null then
    raise exception 'Legacy push device was given a fabricated device_id';
  end if;

  -- Service-role-only budget reservation keeps the preserved counter. The
  -- named arguments match the PostgREST call used by the edge functions.
  perform set_config('request.jwt.claims', json_build_object('role', 'service_role')::text, true);
  set local role service_role;
  select public.reserve_ai_request(actor_id => adult_id, hourly_limit => 10) into allowed;
  if allowed is not true then
    raise exception 'AI budget rejected a request within the preserved counter';
  end if;
  select public.reserve_ai_request(adult_id, 10) into allowed;
  if allowed is not false then
    raise exception 'AI budget allowed a request over the limit';
  end if;
  select count(*) into claimed from public.claim_due_notifications(10);
  select count(*) into claimed_again from public.claim_due_notifications(10);
  reset role;
  if claimed <> 1 then
    raise exception 'Expected one claimable outbox row, got %', claimed;
  end if;
  if claimed_again <> 0 then
    raise exception 'Overlapping dispatch claimed the same row twice';
  end if;
  if (select request_count from public.ai_request_budget where user_id = adult_id) <> 11 then
    raise exception 'AI budget counter did not advance after the upgrade';
  end if;

  -- Window reset still works on the rebuilt table.
  update public.ai_request_budget
     set window_started_at = now() - interval '2 hours'
   where user_id = adult_id;
  perform set_config('request.jwt.claims', json_build_object('role', 'service_role')::text, true);
  set local role service_role;
  select public.reserve_ai_request(adult_id, 10) into allowed;
  reset role;
  if allowed is not true then
    raise exception 'AI budget did not reset after the window';
  end if;
  if (select request_count from public.ai_request_budget where user_id = adult_id) <> 1 then
    raise exception 'AI budget window reset kept the old count';
  end if;

  -- Owner status and retry use the restored telemetry: an exhausted row is
  -- reported, reset to attempt 0 and claimed again.
  select id into sent_id from public.notification_outbox where dedupe_key = 'drift-sent';
  select id into pending_id from public.notification_outbox where dedupe_key = 'drift-pending';
  update public.notification_outbox
     set sent_at = null, read_at = null, claimed_at = null,
         dispatch_attempts = 8, exhausted_at = now()
   where id = sent_id;
  update public.notification_outbox
     set claimed_at = null
   where id = pending_id;

  perform set_config('request.jwt.claim.sub', other_id::text, true);
  perform set_config('request.jwt.claims',
    json_build_object('sub', other_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  if not exists (
    select 1 from public.owner_notification_status(array[sent_id, pending_id]) s
    where s.notification_id = sent_id and s.exhausted = 1 and s.pending = 0
  ) then
    raise exception 'Owner status did not report the exhausted notification';
  end if;
  select public.owner_retry_notice(sent_id) into retried;
  reset role;
  if retried <> 1 then
    raise exception 'Owner retry did not reset the exhausted notification';
  end if;
  if exists (
    select 1 from public.notification_outbox
    where id = sent_id
      and (dispatch_attempts <> 0 or exhausted_at is not null or sent_at is not null)
  ) then
    raise exception 'Owner retry left stale retry telemetry';
  end if;

  perform set_config('request.jwt.claims', json_build_object('role', 'service_role')::text, true);
  set local role service_role;
  select count(*) into claimed_after_retry from public.claim_due_notifications(10);
  reset role;
  if claimed_after_retry <> 2 then
    raise exception 'Retried notification was not claimable again: got %', claimed_after_retry;
  end if;

  -- Client boundaries.
  if has_table_privilege('authenticated', 'public.ai_request_budget', 'SELECT') then
    raise exception 'AI budget table is readable by clients after the upgrade';
  end if;
  if has_function_privilege('authenticated', 'public.reserve_ai_request(uuid,integer)', 'EXECUTE') then
    raise exception 'AI budget can be called by clients after the upgrade';
  end if;
  if to_regprocedure('public.reserve_ai_request(uuid)') is not null then
    raise exception 'Ambiguous reserve_ai_request(uuid) overload exists after the upgrade';
  end if;
  if has_function_privilege('authenticated', 'public.claim_due_notifications(integer)', 'EXECUTE') then
    raise exception 'Authenticated clients can claim notifications after the upgrade';
  end if;
  if has_table_privilege('authenticated', 'public.push_devices', 'INSERT')
     or has_table_privilege('authenticated', 'public.push_devices', 'UPDATE')
     or has_table_privilege('authenticated', 'public.push_devices', 'DELETE') then
    raise exception 'Direct push_devices writes are allowed after the upgrade';
  end if;

  -- Installation-bound registration and takeover refusal.
  perform set_config('request.jwt.claim.sub', adult_id::text, true);
  perform set_config('request.jwt.claims',
    json_build_object('sub', adult_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  perform public.register_push_device('fcm-token-drift-cccccccccccccccccccccccc', 'android',
    'device-cccccccccccccccc');
  reset role;

  perform set_config('request.jwt.claim.sub', other_id::text, true);
  perform set_config('request.jwt.claims',
    json_build_object('sub', other_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  begin
    perform public.register_push_device('fcm-token-drift-cccccccccccccccccccccccc', 'android',
      'device-dddddddddddddddd');
    raise exception 'Push token takeover succeeded after the upgrade';
  exception when insufficient_privilege then
    null;
  end;
  reset role;

  -- Adult/consent gates.
  perform set_config('request.jwt.claim.sub', minor_id::text, true);
  perform set_config('request.jwt.claims',
    json_build_object('sub', minor_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  if public.has_current_health_consent(minor_id) is not false then
    raise exception 'Verified minor regained health consent after the upgrade';
  end if;
  begin
    perform public.set_ai_transfer_permission(true, 'v1');
    raise exception 'Verified minor granted AI transfer consent after the upgrade';
  exception when insufficient_privilege then
    null;
  end;
  reset role;

  perform set_config('request.jwt.claim.sub', adult_id::text, true);
  perform set_config('request.jwt.claims',
    json_build_object('sub', adult_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  perform public.set_ai_transfer_permission(true, 'v1');
  reset role;
  if (select accepted from public.ai_transfer_permissions where user_id = adult_id) is not true then
    raise exception 'Verified adult AI consent failed after the upgrade';
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- Re-apply the migration to prove it is idempotent on the reconciled schema.
-- ---------------------------------------------------------------------------
\ir ../migrations/20261222090000_live_schema_drift_compatibility.sql

select pg_temp.capture_shape('upgraded_twice');

do $$
declare
  mismatch record;
begin
  for mismatch in
    select c.kind, c.digest as expected, u.digest as actual
    from shape_snapshot c
    join shape_snapshot u on u.kind = c.kind
    where c.snapshot = 'canonical'
      and u.snapshot = 'upgraded_twice'
      and c.digest is distinct from u.digest
  loop
    raise exception 'Shape mismatch after the second apply for %: expected %, got %',
      mismatch.kind, mismatch.expected, mismatch.actual;
  end loop;
end $$;

-- ---------------------------------------------------------------------------
-- Cleanup so the shared disposable database stays usable by the other tests.
-- ---------------------------------------------------------------------------
delete from public.ai_request_budget_legacy_archive;
delete from auth.users
 where id in (
   '00000000-0000-4000-8400-000000000001',
   '00000000-0000-4000-8400-000000000002',
   '00000000-0000-4000-8400-000000000003'
 );
