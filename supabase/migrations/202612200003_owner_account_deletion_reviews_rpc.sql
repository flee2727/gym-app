-- Owner RPCs for reviewing and updating member account deletion requests.
-- Direct table access remains restricted to self-SELECT per 202612190006.
begin;

create or replace function public.owner_list_account_deletion_requests()
returns table(
  user_id uuid,
  full_name text,
  role public.app_role,
  requested_at timestamptz,
  status text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not coalesce(public.is_owner(), false) then
    raise exception 'Owner role required' using errcode = '42501';
  end if;

  return query
  select
    r.user_id,
    p.full_name,
    p.role,
    r.requested_at,
    r.status
  from public.account_deletion_requests r
  left join public.profiles p on p.id = r.user_id
  order by
    case r.status
      when 'pending' then 0
      when 'reviewing' then 1
      when 'completed' then 2
      else 3
    end,
    r.requested_at desc;
end;
$$;

revoke all on function public.owner_list_account_deletion_requests() from public, anon;
grant execute on function public.owner_list_account_deletion_requests() to authenticated;

create or replace function public.owner_update_account_deletion_status(
  target_user uuid,
  next_status text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  previous_status text;
begin
  if not coalesce(public.is_owner(), false) then
    raise exception 'Owner role required' using errcode = '42501';
  end if;

  if target_user is null then
    raise exception 'Target user is required' using errcode = '22023';
  end if;

  if next_status is null or next_status not in ('pending', 'reviewing', 'cancelled', 'completed') then
    raise exception 'Invalid account deletion status' using errcode = '22023';
  end if;

  select r.status into previous_status
  from public.account_deletion_requests r
  where r.user_id = target_user
  for update;

  if not found then
    raise exception 'Account deletion request not found' using errcode = 'P0002';
  end if;

  if previous_status = next_status then
    return;
  end if;

  update public.account_deletion_requests
  set status = next_status
  where user_id = target_user;

  insert into public.audit_log(actor_id, action, resource_type, resource_id, details)
  values (
    auth.uid(),
    'update_status',
    'account_deletion_requests',
    target_user,
    jsonb_build_object('previous_status', previous_status, 'status', next_status)
  );
end;
$$;

revoke all on function public.owner_update_account_deletion_status(uuid, text) from public, anon;
grant execute on function public.owner_update_account_deletion_status(uuid, text) to authenticated;

commit;
