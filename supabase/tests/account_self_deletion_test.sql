-- Disposable database only: all test records are rolled back.
begin;

insert into auth.users(id, email, raw_user_meta_data) values
  ('00000000-0000-4000-8600-000000000001', 'delete-member@example.invalid', '{"full_name":"Silinecek Üye"}'),
  ('00000000-0000-4000-8600-000000000002', 'delete-owner@example.invalid', '{"full_name":"Salon Sahibi"}');

update public.profiles set role = 'owner'
where id = '00000000-0000-4000-8600-000000000002';

insert into public.memberships(member_id, starts_at, ends_at)
values ('00000000-0000-4000-8600-000000000001', now() - interval '1 day', now() + interval '30 days');

insert into public.checkins(member_id, checked_in_at)
values ('00000000-0000-4000-8600-000000000001', now());

insert into public.health_forms(member_id, answers)
values ('00000000-0000-4000-8600-000000000001', '{"sport_history":"never"}');

insert into public.account_deletion_requests(user_id)
values ('00000000-0000-4000-8600-000000000001');

do $$
declare
  deleted_member_id uuid := '00000000-0000-4000-8600-000000000001';
  owner_id uuid := '00000000-0000-4000-8600-000000000002';
begin
  if has_function_privilege('anon', 'public.delete_my_member_account()', 'EXECUTE') then
    raise exception 'anonymous execution is allowed';
  end if;

  perform set_config('request.jwt.claim.sub', deleted_member_id::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', deleted_member_id, 'role', 'authenticated')::text, true);
  set local role authenticated;
  perform public.delete_my_member_account();
  reset role;

  if exists (select 1 from auth.users where id = deleted_member_id) then
    raise exception 'auth user still exists after self-deletion';
  end if;
  if exists (select 1 from public.profiles where id = deleted_member_id) then
    raise exception 'profile still exists after self-deletion';
  end if;
  if exists (select 1 from public.memberships where member_id = deleted_member_id) then
    raise exception 'membership still exists after self-deletion';
  end if;
  if exists (select 1 from public.checkins where member_id = deleted_member_id) then
    raise exception 'check-in still exists after self-deletion';
  end if;
  if exists (select 1 from public.account_deletion_requests where user_id = deleted_member_id) then
    raise exception 'deletion request still exists after self-deletion';
  end if;
  if not exists (
    select 1 from public.audit_log
    where action = 'self_delete_account' and resource_id = deleted_member_id
  ) then
    raise exception 'self-deletion audit record is missing';
  end if;

  perform set_config('request.jwt.claim.sub', owner_id::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', owner_id, 'role', 'authenticated')::text, true);
  set local role authenticated;
  begin
    perform public.delete_my_member_account();
    raise exception 'owner account was allowed to self-delete';
  exception when insufficient_privilege then
    null;
  end;
  reset role;

  if not exists (select 1 from auth.users where id = owner_id) then
    raise exception 'owner account was deleted by the member-only RPC';
  end if;
end $$;

rollback;
