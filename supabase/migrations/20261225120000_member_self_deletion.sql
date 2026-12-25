-- Member-initiated permanent account deletion.
-- The client cannot delete auth.users directly, so this audited RPC performs the
-- whole operation atomically after checking the caller is a member.
begin;

create or replace function public.delete_my_member_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  account_id uuid := auth.uid();
  account_role public.app_role;
begin
  if account_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select p.role into account_role
  from public.profiles p
  where p.id = account_id;

  if account_role is null then
    raise exception 'Profile not found' using errcode = 'P0002';
  end if;

  if account_role <> 'member' then
    raise exception 'Only member accounts can use self-deletion' using errcode = '42501';
  end if;

  -- Keep a non-identifying audit record after the account row is removed.
  insert into public.audit_log(actor_id, action, resource_type, resource_id, details)
  values (
    account_id,
    'self_delete_account',
    'profiles',
    account_id,
    jsonb_build_object('requested_at', now())
  );

  -- These two tables intentionally restrict profile deletion so that business
  -- records are not lost silently. A member's own rows are removed explicitly.
  delete from public.checkins where member_id = account_id;
  delete from public.memberships where member_id = account_id;

  -- Deleting the auth row cascades the profile and every member-owned table.
  delete from auth.users where id = account_id;
end;
$$;

revoke all on function public.delete_my_member_account() from public, anon;
grant execute on function public.delete_my_member_account() to authenticated;

comment on function public.delete_my_member_account() is
  'Atomically deletes the authenticated member account, owned rows and auth identity.';

commit;
