-- AI request budgeting and verified-minor safety boundaries.
--
-- Findings addressed:
-- 1. meal-analysis, sports-assistant and owner-assistant call
--    public.reserve_ai_request(actor_id) before contacting the AI provider, but
--    no such function existed. Every AI request failed with 503 and no per-user
--    cost limit existed. The function below is the missing server-side budget.
-- 2. set_ai_transfer_permission and accept_member_nutrition_consent accepted a
--    guardian-verified minor's consent for optional health and AI processing,
--    while meal-analysis already required verified adulthood. Health consent and
--    AI transfer consent are now adult-only until legal review approves a
--    separate minor flow.
begin;

create table if not exists public.ai_request_budget (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  window_started_at timestamptz not null default now(),
  request_count integer not null default 0 check (request_count >= 0),
  updated_at timestamptz not null default now()
);
alter table public.ai_request_budget enable row level security;
revoke all on public.ai_request_budget from public, anon, authenticated;
grant select, insert, update on public.ai_request_budget to service_role;

create or replace function public.reserve_ai_request(
  target_user uuid,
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

-- Verified minors keep access to their own account and membership, but optional
-- health processing stays off until a reviewed minor flow exists.
create or replace function public.has_current_health_consent(target_member uuid)
returns boolean
language sql
stable security definer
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
  if auth.uid() is null or p_accepted is null or p_version is null or p_version not in ('draft-v1', 'v1') then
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
  member uuid := auth.uid();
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

commit;
