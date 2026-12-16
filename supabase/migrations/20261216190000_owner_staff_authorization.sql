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

commit;
