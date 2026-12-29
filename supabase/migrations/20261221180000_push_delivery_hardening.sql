-- Harden push device registration and make outbox dispatch claim-based.
--
-- Findings addressed:
-- 1. Any authenticated account could take over another account's FCM token by
--    calling register_push_device with a known token, receiving that user's
--    notifications. Tokens are now bound to a per-install device identifier
--    that only the device knows, and cross-account takeover is refused unless
--    the device id matches or the stale row is older than 30 days.
-- 2. Overlapping cron runs could both read the same unsent rows and send
--    duplicate pushes. The worker now claims rows atomically with
--    FOR UPDATE SKIP LOCKED, and poison rows are exhausted after 8 attempts.
begin;

alter table public.push_devices
  add column if not exists device_id text
  check (device_id is null or device_id ~ '^[A-Za-z0-9_-]{16,128}$');

create unique index if not exists push_devices_device_id_key
  on public.push_devices(device_id)
  where device_id is not null;

alter table public.notification_outbox
  add column if not exists claimed_at timestamptz,
  add column if not exists dispatch_attempts integer not null default 0,
  add column if not exists last_error text,
  add column if not exists exhausted_at timestamptz;

create index if not exists notification_outbox_claim_idx
  on public.notification_outbox(scheduled_at)
  where sent_at is null and exhausted_at is null;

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

  -- A device registers only its current token; drop the previous token row of
  -- the same installation before the upsert to avoid device_id conflicts.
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

-- Atomic claim used by the trusted push worker. Rows claimed by a crashed run
-- become claimable again after five minutes.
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

-- Schedule the worker when the project has pg_cron, pg_net and the Vault
-- secrets. Missing infrastructure is reported instead of failing the migration.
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

commit;
