-- Disposable database only. The fixtures and deletions are rolled back.
begin;

insert into auth.users (id, email) values
  ('f0000000-0000-4000-8000-000000000081', 'privacy-member@example.invalid'),
  ('f0000000-0000-4000-8000-000000000082', 'privacy-owner@example.invalid');
update public.profiles set role = 'owner' where id = 'f0000000-0000-4000-8000-000000000082';
insert into auth.sessions (id, user_id, created_at, updated_at) values
  ('f0000000-0000-4000-8000-000000000083', 'f0000000-0000-4000-8000-000000000081', now() - interval '1 hour', now()),
  ('f0000000-0000-4000-8000-000000000084', 'f0000000-0000-4000-8000-000000000081', now(), now()),
  ('f0000000-0000-4000-8000-000000000085', 'f0000000-0000-4000-8000-000000000082', now(), now());
insert into public.checkins(member_id)
values ('f0000000-0000-4000-8000-000000000081');
insert into public.memberships(member_id, starts_at, ends_at)
values ('f0000000-0000-4000-8000-000000000081', now(), now() + interval '1 day');
insert into public.activity_share_preferences(member_id,share_steps)
values ('f0000000-0000-4000-8000-000000000081', true);
insert into public.shared_daily_activity(member_id,activity_date,steps)
values ('f0000000-0000-4000-8000-000000000081', (now() at time zone 'Europe/Istanbul')::date - 1, 4000);
insert into public.account_deletion_requests(user_id)
values ('f0000000-0000-4000-8000-000000000081');
insert into public.gym_settings(gym_name, gym_address, contact_phone, kvkk_notice, kvkk_notice_version, membership_contract_text, membership_contract_version)
values ('Disposable privacy test', 'Test address', '000000000', repeat('Privacy fixture. ', 10), 'privacy-fixture-v1', repeat('Test contract. ', 20), 'privacy-fixture-v1');
update public.gym_settings
set kvkk_notice = repeat('Privacy fixture. ', 10), kvkk_notice_version = 'privacy-fixture-v1',
    membership_contract_text = repeat('Test contract. ', 20), membership_contract_version = 'privacy-fixture-v1';

do $$
declare
  member_account_id constant uuid := 'f0000000-0000-4000-8000-000000000081';
  owner_id constant uuid := 'f0000000-0000-4000-8000-000000000082';
begin
  if has_function_privilege('anon', 'public.delete_my_member_account()', 'EXECUTE')
     or has_function_privilege('authenticated', 'public.request_my_account_deletion()', 'EXECUTE')
     or has_function_privilege('authenticated', 'public.owner_list_account_deletion_requests()', 'EXECUTE')
     or has_table_privilege('authenticated', 'h2h_private.archived_member_contracts', 'SELECT,INSERT,UPDATE,DELETE')
     or has_table_privilege('anon', 'h2h_private.archived_member_contracts', 'SELECT,INSERT,UPDATE,DELETE')
     or has_table_privilege('service_role', 'h2h_private.archived_member_contracts', 'SELECT,INSERT,UPDATE,DELETE') then
    raise exception 'Account erasure grants are incorrect';
  end if;

  perform set_config('request.jwt.claim.sub', member_account_id::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', member_account_id, 'session_id', 'f0000000-0000-4000-8000-000000000083')::text, true);
  set local role authenticated;
  perform public.complete_member_onboarding(
    '{"sport_history":"a private string","other_condition_note":"must not persist"}',
    true, 'privacy-fixture-v1', 'privacy-fixture-v1', 'Test Member'
  );
  if not public.optional_health_collection_paused()
     or not exists(select from public.shared_daily_activity where member_id = member_account_id) then
    raise exception 'Privacy hold blocked a member from seeing prior activity';
  end if;
  begin
    insert into public.shared_daily_activity(member_id,activity_date,steps)
    values (member_account_id,(now() at time zone 'Europe/Istanbul')::date, 5000);
    raise exception 'Activity was stored during the privacy hold';
  exception when insufficient_privilege then
    null;
  end;
  begin
    perform public.delete_my_member_account();
    raise exception 'An old session deleted an account';
  exception when sqlstate 'PT428' then
    null;
  end;
  reset role;

  if not exists (select 1 from public.health_forms h where h.member_id = member_account_id
                  and h.answers->>'health_data_shared' = 'false'
                  and not (h.answers ? 'other_condition_note')
                  and coalesce(h.answers->>'sport_history', '') <> 'a private string')
     or exists (select 1 from public.consents c where c.member_id = member_account_id and c.consent_kind = 'health_data' and c.accepted) then
    raise exception 'Unverified onboarding retained health data or accepted consent';
  end if;

  update public.health_forms
  set answers = answers || '{"other_condition_note":"Existing fixture"}'::jsonb
  where member_id = member_account_id;
  set local role authenticated;
  perform public.complete_member_onboarding(
    '{"other_condition_note":"New fixture"}', true, 'privacy-fixture-v1', 'privacy-fixture-v1', 'Test Member'
  );
  reset role;
  if not exists (select from public.health_forms h
    where h.member_id = member_account_id and h.answers->>'other_condition_note' = 'Existing fixture') then
    raise exception 'The pause overwrote a prior health record';
  end if;

  perform set_config('request.jwt.claim.sub', owner_id::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', owner_id, 'session_id', 'f0000000-0000-4000-8000-000000000085')::text, true);
  set local role authenticated;
  if exists (select from public.shared_daily_activity where member_id = member_account_id) then
    raise exception 'Staff can still read shared activity during the pause';
  end if;
  begin
    perform public.delete_my_member_account();
    raise exception 'Owner used member-only erasure';
  exception when insufficient_privilege then
    null;
  end;
  reset role;

  perform set_config('request.jwt.claim.sub', member_account_id::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', member_account_id, 'session_id', 'f0000000-0000-4000-8000-000000000084')::text, true);
  set local role authenticated;
  update public.activity_share_preferences set share_steps = false where member_id = member_account_id;
  if not exists(select from public.activity_share_preferences where member_id = member_account_id and not share_steps) then
    raise exception 'Members cannot withdraw activity sharing during the hold';
  end if;
  perform public.delete_my_member_account();
  reset role;

  if exists (select 1 from auth.users u where u.id = member_account_id)
     or exists (select 1 from auth.sessions s where s.user_id = member_account_id)
     or exists (select 1 from public.profiles p where p.id = member_account_id)
     or exists (select 1 from public.checkins c where c.member_id = member_account_id)
     or exists (select 1 from public.memberships m where m.member_id = member_account_id)
     or exists (select 1 from public.health_forms h where h.member_id = member_account_id)
     or exists (select 1 from public.account_deletion_requests r where r.user_id = member_account_id)
     or exists (select 1 from public.audit_log a where a.actor_id = member_account_id or a.resource_id = member_account_id)
     or exists (select 1 from public.contracts c where c.member_id = member_account_id)
     or not exists (
        select 1 from h2h_private.archived_member_contracts a
        where a.contract_version = 'privacy-fixture-v1' and a.signature_data = 'Test Member'
     )
     or not exists (select 1 from auth.users u where u.id = owner_id) then
    raise exception 'Self-erasure did not remove the selected member only';
  end if;
end;
$$;
rollback;
