-- Forward-only compatibility migration for the schema drift verified against
-- the live project.
--
-- Live drift reconciled here:
--   1. public.ai_request_budget had the legacy shape
--      (bucket, window_start, used) while the repository and the edge
--      functions expect (user_id, window_started_at, request_count, updated_at).
--      The migration rebuilds the table, carries consumed counters over and
--      archives rows whose bucket cannot be mapped to a profile instead of
--      silently deleting them.
--   2. public.notification_outbox was missing the claim/retry telemetry
--      (claimed_at, dispatch_attempts, last_error, exhausted_at) used by the
--      push worker. Existing rows start with dispatch_attempts = 0.
--   3. public.push_devices was missing device_id, so the token takeover
--      protection could not bind a token to an installation.
--
-- The live project may have recorded the original migrations as applied while
-- these objects never matched. This migration therefore re-asserts the RPC
-- contracts and the adult/consent gates from 20261221180000 and 20261221181000
-- instead of relying on those migrations being re-run.
--
-- The migration is safe to apply to a clean install and safe to re-run.
begin;

-- ---------------------------------------------------------------------------
-- 1. ai_request_budget: adopt the legacy (bucket, window_start, used) shape.
-- ---------------------------------------------------------------------------
do $budget$
declare
  legacy_columns integer;
  bucket_udt text;
  bucket_expr text;
begin
  if to_regclass('public.ai_request_budget') is null then
    create table public.ai_request_budget (
      user_id uuid not null,
      window_started_at timestamptz not null default now(),
      request_count integer not null default 0,
      updated_at timestamptz not null default now()
    );
  end if;

  select count(*) into legacy_columns
  from information_schema.columns
  where table_schema = 'public'
    and table_name = 'ai_request_budget'
    and column_name in ('bucket', 'window_start', 'used');

  if legacy_columns > 0 and legacy_columns < 3 then
    raise exception
      'Unexpected ai_request_budget drift: only % of (bucket, window_start, used) exist',
      legacy_columns;
  end if;

  if legacy_columns = 3 then
    select c.udt_name into bucket_udt
    from information_schema.columns c
    where c.table_schema = 'public'
      and c.table_name = 'ai_request_budget'
      and c.column_name = 'bucket';

    if bucket_udt = 'uuid' then
      bucket_expr := 'b.bucket';
    else
      bucket_expr := format(
        'nullif(substring(b.bucket::text from %L), '''')::uuid',
        '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}'
      );
    end if;

    create table if not exists public.ai_request_budget_legacy_archive (
      legacy_bucket text,
      window_start timestamptz,
      used bigint,
      reason text not null,
      archived_at timestamptz not null default now()
    );
    alter table public.ai_request_budget_legacy_archive enable row level security;
    revoke all on public.ai_request_budget_legacy_archive from public, anon, authenticated;

    -- Keep rows that cannot be attributed to a profile for manual review.
    execute format($archive$
      insert into public.ai_request_budget_legacy_archive
        (legacy_bucket, window_start, used, reason)
      select b.bucket::text,
             b.window_start::timestamptz,
             coalesce(b.used, 0)::bigint,
             case
               when %s is null then 'bucket_without_user_id'
               else 'profile_not_found'
             end
      from public.ai_request_budget b
      where %s is null
         or not exists (select 1 from public.profiles p where p.id = %s)
    $archive$, bucket_expr, bucket_expr, bucket_expr);

    alter table public.ai_request_budget
      add column if not exists user_id uuid,
      add column if not exists window_started_at timestamptz,
      add column if not exists request_count integer,
      add column if not exists updated_at timestamptz;

    execute format($backfill$
      update public.ai_request_budget b
         set user_id = coalesce(b.user_id, %s),
             window_started_at = coalesce(b.window_started_at, b.window_start::timestamptz, now()),
             request_count = least(
               greatest(coalesce(b.request_count, b.used, 0), 0),
               2147483647
             )::integer,
             updated_at = coalesce(b.updated_at, now())
       where coalesce(b.user_id, %s) is not null
         and exists (
           select 1 from public.profiles p
           where p.id = coalesce(b.user_id, %s)
         )
    $backfill$, bucket_expr, bucket_expr, bucket_expr);

    -- Rebuild so the column order, constraints and defaults match a clean
    -- install. Multiple legacy buckets for the same user keep their combined
    -- consumed count, which is the conservative choice for a rate limit.
    drop table if exists public.ai_request_budget_rebuilt;
    create table public.ai_request_budget_rebuilt (
      user_id uuid not null,
      window_started_at timestamptz not null default now(),
      request_count integer not null default 0,
      updated_at timestamptz not null default now()
    );

    insert into public.ai_request_budget_rebuilt
      (user_id, window_started_at, request_count, updated_at)
    select b.user_id,
           max(b.window_started_at) as window_started_at,
           least(sum(b.request_count)::bigint, 2147483647)::integer as request_count,
           max(b.updated_at) as updated_at
    from public.ai_request_budget b
    where b.user_id is not null
    group by b.user_id;

    drop table public.ai_request_budget;
    alter table public.ai_request_budget_rebuilt rename to ai_request_budget;
    alter table public.ai_request_budget
      add constraint ai_request_budget_pkey primary key (user_id);
    alter table public.ai_request_budget
      add constraint ai_request_budget_request_count_check check (request_count >= 0);
    alter table public.ai_request_budget
      add constraint ai_request_budget_user_id_fkey
      foreign key (user_id) references public.profiles(id) on delete cascade;
  end if;
end
$budget$;

alter table public.ai_request_budget enable row level security;
revoke all on public.ai_request_budget from public, anon, authenticated;
grant select, insert, update on public.ai_request_budget to service_role;

-- ---------------------------------------------------------------------------
-- 2. notification_outbox: restore claim/retry telemetry and the worker RPCs.
-- ---------------------------------------------------------------------------
alter table public.notification_outbox
  add column if not exists read_at timestamptz,
  add column if not exists priority text,
  add column if not exists claimed_at timestamptz,
  add column if not exists dispatch_attempts integer,
  add column if not exists last_error text,
  add column if not exists exhausted_at timestamptz;

update public.notification_outbox
   set priority = 'normal'
 where priority is null;
update public.notification_outbox
   set dispatch_attempts = 0
 where dispatch_attempts is null;

alter table public.notification_outbox
  alter column priority set default 'normal',
  alter column priority set not null,
  alter column dispatch_attempts set default 0,
  alter column dispatch_attempts set not null;

alter table public.notification_outbox
  drop constraint if exists notification_outbox_priority_valid;
alter table public.notification_outbox
  add constraint notification_outbox_priority_valid
  check (priority in ('normal', 'urgent'));

create index if not exists notification_outbox_claim_idx
  on public.notification_outbox(scheduled_at)
  where sent_at is null and exhausted_at is null;

alter table public.notification_outbox enable row level security;

do $notification_policies$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'notification_outbox'
      and policyname = 'notification_outbox_recipient_read'
  ) then
    create policy notification_outbox_recipient_read on public.notification_outbox
      for select to authenticated using (recipient_id = (select auth.uid()));
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'notification_outbox'
      and policyname = 'notification_due_guard'
  ) then
    create policy notification_due_guard on public.notification_outbox
      as restrictive for select to authenticated
      using (public.is_owner() or scheduled_at <= now());
  end if;
end
$notification_policies$;

drop policy if exists notification_outbox_owner_manage on public.notification_outbox;
create policy notification_outbox_owner_manage on public.notification_outbox
for all to authenticated
using (public.is_owner())
with check (public.is_owner());

grant select on table public.notification_outbox to authenticated;
grant insert, update, delete on table public.notification_outbox to authenticated;
grant select, update on table public.notification_outbox to service_role;

create or replace function public.member_mark_notification_read(target_notification uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  update public.notification_outbox
     set read_at = coalesce(read_at, now())
   where id = target_notification
     and recipient_id = (select auth.uid());
  if not found then
    raise exception 'Notification not found' using errcode = 'P0002';
  end if;
end;
$$;
revoke all on function public.member_mark_notification_read(uuid) from public, anon;
grant execute on function public.member_mark_notification_read(uuid) to authenticated;

create or replace function public.owner_notification_status(ids uuid[])
returns table(
  notification_id uuid,
  accepted bigint,
  exhausted bigint,
  pending bigint,
  sent boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null or not public.is_owner() then
    raise exception 'Owner role required' using errcode = '42501';
  end if;

  return query
  select n.id,
         case when n.sent_at is not null then 1::bigint else 0::bigint end as accepted,
         case when n.exhausted_at is not null then 1::bigint else 0::bigint end as exhausted,
         case when n.sent_at is null and n.exhausted_at is null
              then 1::bigint else 0::bigint end as pending,
         n.sent_at is not null as sent
  from public.notification_outbox n
  where n.id = any(ids);
end;
$$;
revoke all on function public.owner_notification_status(uuid[]) from public, anon;
grant execute on function public.owner_notification_status(uuid[]) to authenticated;

create or replace function public.owner_retry_notice(p_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  affected integer;
begin
  if (select auth.uid()) is null or not public.is_owner() then
    raise exception 'Owner role required' using errcode = '42501';
  end if;

  update public.notification_outbox
     set scheduled_at = now(),
         sent_at = null,
         claimed_at = null,
         dispatch_attempts = 0,
         exhausted_at = null,
         last_error = null
   where id = p_id
     and read_at is null;
  get diagnostics affected = row_count;
  return affected;
end;
$$;
revoke all on function public.owner_retry_notice(uuid) from public, anon;
grant execute on function public.owner_retry_notice(uuid) to authenticated;

-- Atomic claim used by the trusted push worker. Rows claimed by a crashed run
-- become claimable again after five minutes; poison rows stop after 8 attempts.
create or replace function public.claim_due_notifications(p_limit integer default 50)
returns table(
  id uuid,
  recipient_id uuid,
  event_type text,
  title text,
  body text,
  dispatch_attempts integer
)
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select auth.role()) is not null and (select auth.role()) <> 'service_role' then
    raise exception 'Service role required' using errcode = '42501';
  end if;

  return query
  with claimed as (
    select o.id
    from public.notification_outbox o
    where o.sent_at is null
      and o.exhausted_at is null
      and o.scheduled_at <= now()
      and (o.claimed_at is null or o.claimed_at < now() - interval '5 minutes')
      and o.dispatch_attempts < 8
    order by o.scheduled_at
    limit greatest(1, least(coalesce(p_limit, 50), 200))
    for update skip locked
  )
  update public.notification_outbox n
  set claimed_at = now(),
      dispatch_attempts = n.dispatch_attempts + 1
  from claimed c
  where n.id = c.id
  returning n.id, n.recipient_id, n.event_type, n.title, n.body, n.dispatch_attempts;
end;
$$;
revoke all on function public.claim_due_notifications(integer) from public, anon, authenticated;
grant execute on function public.claim_due_notifications(integer) to service_role;

-- ---------------------------------------------------------------------------
-- 3. push_devices: restore device_id and the installation-bound RPC contract.
-- ---------------------------------------------------------------------------
alter table public.push_devices
  add column if not exists device_id text;

do $device_check$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.push_devices'::regclass
      and conname = 'push_devices_device_id_check'
  ) then
    alter table public.push_devices
      add constraint push_devices_device_id_check
      check (device_id is null or device_id ~ '^[A-Za-z0-9_-]{16,128}$');
  end if;
end
$device_check$;

create unique index if not exists push_devices_device_id_key
  on public.push_devices(device_id)
  where device_id is not null;

alter table public.push_devices enable row level security;

do $device_policy$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'push_devices'
      and policyname = 'push_devices_own_rows'
  ) then
    create policy push_devices_own_rows on public.push_devices
      for all to authenticated
      using (user_id = (select auth.uid()))
      with check (user_id = (select auth.uid()));
  end if;
end
$device_policy$;

revoke all on public.push_devices from public, anon;
revoke insert, update, delete on public.push_devices from authenticated;
grant select on public.push_devices to authenticated;
grant select, delete on public.push_devices to service_role;

drop function if exists public.register_push_device(text, text);

create or replace function public.register_push_device(
  target_token text,
  target_platform text,
  target_device_id text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := (select auth.uid());
  bound_user uuid;
  bound_device text;
  bound_updated timestamptz;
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
  if target_device_id is null or target_device_id !~ '^[A-Za-z0-9_-]{16,128}$' then
    raise exception 'Invalid device identifier' using errcode = '22023';
  end if;
  if not exists (select 1 from public.profiles p where p.id = actor) then
    raise exception 'Profile required' using errcode = '42501';
  end if;

  select d.user_id, d.device_id, d.updated_at
    into bound_user, bound_device, bound_updated
  from public.push_devices d
  where d.token = target_token
  for update;

  if found and bound_user <> actor then
    if bound_device is distinct from target_device_id
       and bound_updated > now() - interval '30 days' then
      raise exception 'Push token is already bound to another device'
        using errcode = '42501';
    end if;
  end if;

  delete from public.push_devices
  where device_id = target_device_id
    and user_id = actor
    and token <> target_token;

  delete from public.push_devices
  where token = target_token
    and user_id <> actor;

  insert into public.push_devices(user_id, token, platform, device_id, updated_at)
  values (actor, target_token, target_platform, target_device_id, now())
  on conflict (token) do update
    set user_id = excluded.user_id,
        platform = excluded.platform,
        device_id = excluded.device_id,
        updated_at = now();
end;
$$;
revoke all on function public.register_push_device(text, text, text) from public, anon;
grant execute on function public.register_push_device(text, text, text) to authenticated;

create or replace function public.unregister_push_device(target_token text)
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
  if target_token is null then
    return;
  end if;

  delete from public.push_devices
  where token = target_token and user_id = actor;
end;
$$;
revoke all on function public.unregister_push_device(text) from public, anon;
grant execute on function public.unregister_push_device(text) to authenticated;

-- ---------------------------------------------------------------------------
-- 4. AI budget RPC contract: edge functions call reserve_ai_request(actor_id).
-- ---------------------------------------------------------------------------
drop function if exists public.reserve_ai_request(uuid, integer);
drop function if exists public.reserve_ai_request(uuid);

create function public.reserve_ai_request(
  actor_id uuid,
  hourly_limit integer default 30
)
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
  if actor_id is null
     or not exists (select 1 from public.profiles p where p.id = actor_id) then
    raise exception 'Profile required' using errcode = '22023';
  end if;

  insert into public.ai_request_budget(user_id, window_started_at, request_count, updated_at)
  values (actor_id, now(), 1, now())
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

-- ---------------------------------------------------------------------------
-- 5. Re-assert the adult/consent gates that share the drifted migration.
-- ---------------------------------------------------------------------------
create or replace function h2h_audit_private.is_verified_adult(target_user uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1
    from public.age_verification a
    join public.profiles p on p.id = a.user_id
    where a.user_id = target_user
      and a.revoked_at is null
      and a.verified_by is not null
      and a.verified_birth_date = p.birth_date
      and a.verified_birth_date <= (current_date - interval '18 years')::date
  );
$$;
revoke all on function h2h_audit_private.is_verified_adult(uuid) from public, anon, authenticated;

create or replace function h2h_audit_private.is_verified_minor(target_user uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1
    from public.age_verification a
    join public.profiles p on p.id = a.user_id
    where a.user_id = target_user
      and a.revoked_at is null
      and a.verified_by is not null
      and a.verified_birth_date = p.birth_date
      and a.verified_birth_date > (current_date - interval '18 years')::date
  );
$$;
revoke all on function h2h_audit_private.is_verified_minor(uuid) from public, anon, authenticated;

create or replace function public.is_verified_adult(target_user uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select case
    when (select auth.uid()) is null or target_user is null then false
    when (select auth.uid()) <> target_user
      and not coalesce(public.is_owner(), false)
      and not coalesce(public.has_active_assignment(target_user), false)
    then false
    else coalesce(h2h_audit_private.is_verified_adult(target_user), false)
  end;
$$;
revoke all on function public.is_verified_adult(uuid) from public, anon;
grant execute on function public.is_verified_adult(uuid) to authenticated;

create or replace function public.has_current_health_consent(target_member uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when (select auth.uid()) is not null
      and ((select auth.uid()) = target_member
        or public.is_owner()
        or public.has_active_assignment(target_member))
      and not coalesce(h2h_audit_private.is_verified_minor(target_member), false)
    then coalesce((
      select c.accepted
      from public.consents c
      where c.member_id = target_member
        and c.consent_kind = 'health_data'
        and c.version = 'v1.1'
      order by c.created_at desc, c.accepted asc, c.id desc
      limit 1
    ), false)
    else false
  end;
$$;
revoke all on function public.has_current_health_consent(uuid) from public, anon;
grant execute on function public.has_current_health_consent(uuid) to authenticated;

create or replace function public.set_ai_transfer_permission(
  p_accepted boolean,
  p_version text
) returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null
     or p_accepted is null
     or p_version is null
     or p_version not in ('draft-v1', 'v1') then
    raise exception 'Invalid request' using errcode = '42501';
  end if;

  if p_accepted and not coalesce(h2h_audit_private.is_verified_adult(auth.uid()), false) then
    raise exception 'Verified adult status is required for AI transfer consent'
      using errcode = '42501';
  end if;

  insert into public.ai_transfer_permissions(user_id, notice_version, accepted)
  values (auth.uid(), p_version, p_accepted)
  on conflict (user_id) do update
  set notice_version = excluded.notice_version,
      accepted = excluded.accepted,
      updated_at = now();

  insert into public.audit_log(actor_id, action, resource_type, resource_id)
  values (
    auth.uid(),
    case when p_accepted then 'accept_ai_transfer' else 'withdraw_ai_transfer' end,
    'ai_transfer_permissions',
    auth.uid()
  );
end;
$$;
revoke all on function public.set_ai_transfer_permission(boolean, text) from public, anon;
grant execute on function public.set_ai_transfer_permission(boolean, text) to authenticated;

create or replace function public.accept_member_nutrition_consent()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  member uuid := (select auth.uid());
begin
  if member is null or public.current_app_role() is distinct from 'member'::public.app_role then
    raise exception 'Member role required' using errcode = '42501';
  end if;
  if not coalesce(h2h_audit_private.is_verified_adult(member), false) then
    raise exception 'Verified adult status is required for optional health processing'
      using errcode = '42501';
  end if;

  perform 1 from public.profiles where id = member for update;

  if not public.member_has_active_pt(member) then
    raise exception 'Active PT assignment required' using errcode = '42501';
  end if;

  if not public.has_current_health_consent(member) then
    insert into public.consents(member_id, consent_kind, version, accepted, accepted_at)
      values(member, 'health_data', 'v1.1', true, now());
    insert into public.audit_log(actor_id, action, resource_type, resource_id)
      values(member, 'accept_nutrition_consent', 'consents', member);
  end if;
end;
$$;
revoke all on function public.accept_member_nutrition_consent() from public, anon;
grant execute on function public.accept_member_nutrition_consent() to authenticated;

-- ---------------------------------------------------------------------------
-- 6. Schedule the push worker when pg_cron, pg_net and the Vault secrets exist.
-- ---------------------------------------------------------------------------
do $cron$
declare
  secrets_ready boolean := false;
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron')
     and to_regclass('cron.job') is not null
     and exists (select 1 from pg_extension where extname = 'pg_net')
     and to_regclass('vault.decrypted_secrets') is not null then
    execute $q$
      select count(*) = 2 from vault.decrypted_secrets
      where name in ('h2h_push_worker_url', 'h2h_push_worker_secret')
    $q$ into secrets_ready;
  end if;

  if secrets_ready then
    perform cron.schedule(
      'h2h-push-delivery',
      '* * * * *',
      $job$
      select net.http_post(
        url := (select decrypted_secret from vault.decrypted_secrets where name = 'h2h_push_worker_url'),
        headers := jsonb_build_object(
          'Content-Type', 'application/json',
          'x-push-worker-secret', (select decrypted_secret from vault.decrypted_secrets where name = 'h2h_push_worker_secret')
        ),
        body := '{}'::jsonb,
        timeout_milliseconds := 20000
      );
      $job$
    );
  else
    raise notice 'Push delivery cron was not scheduled. Configure pg_cron, pg_net, and Vault secrets h2h_push_worker_url and h2h_push_worker_secret.';
  end if;
end
$cron$;

-- ---------------------------------------------------------------------------
-- 7. Fail closed if the reconciled shape is still not the expected one.
-- ---------------------------------------------------------------------------
do $verify$
begin
  if not exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'ai_request_budget'
      and column_name = 'user_id'
  ) or not exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'ai_request_budget'
      and column_name = 'request_count'
  ) then
    raise exception 'ai_request_budget was not reconciled to the canonical shape';
  end if;
  if not (select relrowsecurity from pg_class where oid = 'public.ai_request_budget'::regclass) then
    raise exception 'RLS is not enabled on ai_request_budget';
  end if;
  if has_table_privilege('authenticated', 'public.ai_request_budget', 'SELECT')
     or has_table_privilege('anon', 'public.ai_request_budget', 'SELECT') then
    raise exception 'ai_request_budget is readable by clients';
  end if;
  if to_regprocedure('public.reserve_ai_request(uuid)') is not null then
    raise exception 'Ambiguous reserve_ai_request(uuid) overload exists';
  end if;
  if has_function_privilege('authenticated', 'public.reserve_ai_request(uuid,integer)', 'EXECUTE')
     or has_function_privilege('anon', 'public.reserve_ai_request(uuid,integer)', 'EXECUTE')
     or not has_function_privilege('service_role', 'public.reserve_ai_request(uuid,integer)', 'EXECUTE') then
    raise exception 'AI budget reservation must be service-role only';
  end if;

  if not exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'notification_outbox'
      and column_name = 'claimed_at'
  ) or not exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'notification_outbox'
      and column_name = 'dispatch_attempts'
  ) or not exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'notification_outbox'
      and column_name = 'last_error'
  ) or not exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'notification_outbox'
      and column_name = 'exhausted_at'
  ) then
    raise exception 'notification_outbox retry telemetry is still missing';
  end if;
  if has_function_privilege('authenticated', 'public.claim_due_notifications(integer)', 'EXECUTE')
     or has_function_privilege('anon', 'public.claim_due_notifications(integer)', 'EXECUTE')
     or not has_function_privilege('service_role', 'public.claim_due_notifications(integer)', 'EXECUTE') then
    raise exception 'Push dispatch claims must be service-role only';
  end if;

  if not exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'push_devices'
      and column_name = 'device_id'
  ) then
    raise exception 'push_devices.device_id is still missing';
  end if;
  if has_table_privilege('authenticated', 'public.push_devices', 'INSERT')
     or has_table_privilege('authenticated', 'public.push_devices', 'UPDATE')
     or has_table_privilege('authenticated', 'public.push_devices', 'DELETE') then
    raise exception 'Direct push_devices writes are allowed';
  end if;
  if to_regprocedure('public.register_push_device(text,text)') is not null then
    raise exception 'Token-only push registration overload still exists';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname = 'register_push_device'
      and p.prosecdef
      and p.proargnames = array['target_token', 'target_platform', 'target_device_id']
  ) then
    raise exception 'Installation-bound push registration RPC is missing';
  end if;

  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname = 'has_current_health_consent'
      and p.prosecdef
  ) then
    raise exception 'Health consent gate is missing';
  end if;
  if (
    select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname in ('is_verified_adult', 'set_ai_transfer_permission', 'accept_member_nutrition_consent')
      and p.prosecdef
  ) <> 3 then
    raise exception 'Adult/consent gates are incomplete';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname = 'member_has_active_pt'
      and p.prosecdef
  ) then
    raise exception 'Member PT assignment helper required by the consent gate is missing';
  end if;
end
$verify$;

commit;
