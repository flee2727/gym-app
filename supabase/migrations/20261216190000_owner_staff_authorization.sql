-- Owner-controlled staff authorization for existing member accounts.
begin;

create or replace function public.owner_set_staff_role(
  target_user uuid,
  target_role public.app_role
) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  previous_role public.app_role;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if public.current_app_role() is distinct from 'owner'::public.app_role then
    raise exception 'Salon owner role required' using errcode = '42501';
  end if;
  if target_user is null or target_user = (select auth.uid()) then
    raise exception 'You cannot change your own staff role';
  end if;
  if target_role not in (
    'member'::public.app_role,
    'pt'::public.app_role,
    'dietitian'::public.app_role,
    'reception'::public.app_role
  ) then
    raise exception 'Only member, PT, dietitian or reception roles can be assigned';
  end if;

  select role into previous_role
    from public.profiles
   where id = target_user
   for update;
  if not found then
    raise exception 'Target account not found';
  end if;
  if previous_role = 'owner'::public.app_role then
    raise exception 'Owner accounts cannot be changed through staff management';
  end if;

  update public.profiles
     set role = target_role, updated_at = now()
   where id = target_user;

  insert into public.audit_log(actor_id, action, resource_type, resource_id, details)
  values (
    (select auth.uid()),
    case when target_role = 'member'::public.app_role then 'staff_role_revoked' else 'staff_role_granted' end,
    'profile',
    target_user,
    jsonb_build_object('previous_role', previous_role, 'new_role', target_role)
  );
end;
$$;

revoke all on function public.owner_set_staff_role(uuid, public.app_role) from public, anon;
grant execute on function public.owner_set_staff_role(uuid, public.app_role) to authenticated;


-- Owners can create a pending freeze request on behalf of a member.
-- The existing owner_review_freeze_request RPC remains the only approval path.
create or replace function public.owner_create_freeze_request(
  target_member uuid,
  starts_on date,
  ends_on date,
  request_reason text default null
) returns uuid
language plpgsql
security definer
set search_path = ''
as $
declare
  actor uuid := (select auth.uid());
  local_day date := (now() at time zone 'Europe/Istanbul')::date;
  freeze_days integer;
  allowed_days integer;
  freeze_start timestamptz;
  freeze_end timestamptz;
  new_request_id uuid;
begin
  if actor is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if public.current_app_role() is distinct from 'owner'::public.app_role then
    raise exception 'Salon owner role required' using errcode = '42501';
  end if;
  if target_member is null or not exists (
    select 1 from public.profiles p
    where p.id = target_member and p.role = 'member'::public.app_role
  ) then
    raise exception 'Target member account required' using errcode = '42501';
  end if;
  if starts_on is null or ends_on is null or starts_on < local_day or ends_on < starts_on then
    raise exception 'Freeze dates must be valid and cannot start in the past';
  end if;

  perform pg_advisory_xact_lock(hashtextextended('freeze:' || target_member::text, 0));

  freeze_days := ends_on - starts_on + 1;
  select gs.freeze_limit_days into allowed_days
  from public.gym_settings gs
  order by gs.created_at
  limit 1;
  if allowed_days is null or freeze_days > allowed_days then
    raise exception 'Requested freeze period exceeds the gym freeze limit';
  end if;

  freeze_start := starts_on::timestamp at time zone 'Europe/Istanbul';
  freeze_end := (ends_on + 1)::timestamp at time zone 'Europe/Istanbul';
  if not exists (
    select 1 from public.memberships m
    where m.member_id = target_member
      and m.status = 'active'::public.membership_status
      and m.starts_at <= freeze_start
      and m.ends_at >= freeze_end
  ) then
    raise exception 'An active membership must cover the complete freeze period';
  end if;
  if exists (
    select 1 from public.freeze_requests f
    where f.member_id = target_member
      and f.status in ('pending'::public.freeze_request_status, 'approved'::public.freeze_request_status)
      and f.starts_on <= ends_on
      and f.ends_on >= starts_on
  ) then
    raise exception 'Another pending or approved freeze request overlaps these dates';
  end if;

  insert into public.freeze_requests(member_id, starts_on, ends_on, reason)
  values (target_member, starts_on, ends_on, nullif(trim(request_reason), ''))
  returning id into new_request_id;

  insert into public.audit_log(actor_id, action, resource_type, resource_id, details)
  values (
    actor, 'create', 'freeze_request', new_request_id,
    jsonb_build_object('member_id', target_member, 'starts_on', starts_on, 'ends_on', ends_on)
  );
  return new_request_id;
end;
$;

revoke all on function public.owner_create_freeze_request(uuid, date, date, text) from public, anon;
grant execute on function public.owner_create_freeze_request(uuid, date, date, text) to authenticated;

commit;
