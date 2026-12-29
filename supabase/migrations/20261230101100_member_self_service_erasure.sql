begin;

create function public.delete_my_member_account()
returns void language plpgsql security definer set search_path = ''
as $$
declare
  account_id uuid := auth.uid();
  session_ref text := auth.jwt() ->> 'session_id';
  account_role public.app_role;
begin
  if account_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if session_ref is null or session_ref !~ '^[0-9a-fA-F-]{36}$' then
    raise exception 'Recent sign-in required' using errcode = 'PT428';
  end if;
  if not exists (
    select 1 from auth.sessions s
    where s.id = session_ref::uuid and s.user_id = account_id
      and s.created_at >= now() - interval '10 minutes'
  ) then
    raise exception 'Recent sign-in required' using errcode = 'PT428';
  end if;

  select p.role into account_role from public.profiles p where p.id = account_id for update;
  if account_role is distinct from 'member'::public.app_role then
    raise exception 'Only a member may delete their account' using errcode = '42501';
  end if;

  -- Operational tables have restrictive foreign keys. Delete these explicitly
  -- before removing the auth identity and cascading member-owned app rows.
  delete from public.checkins where member_id = account_id;
  delete from public.memberships where member_id = account_id;

  -- Remove directly linked identifiers and optional metadata from history.
  update public.audit_log set actor_id = null, resource_id = null, details = '{}'::jsonb
    where actor_id = account_id or resource_id = account_id;
  delete from auth.users where id = account_id;

  insert into public.audit_log(action, resource_type)
  values ('self_delete_account', 'profiles');
end;
$$;
revoke all on function public.delete_my_member_account() from public, anon;
grant execute on function public.delete_my_member_account() to authenticated;

-- Old installations must not turn a request button into a destructive action.
revoke execute on function public.request_my_account_deletion() from authenticated;
revoke execute on function public.owner_list_account_deletion_requests() from authenticated;
revoke execute on function public.owner_update_account_deletion_status(uuid,text) from authenticated;

notify pgrst, 'reload schema';
commit;
