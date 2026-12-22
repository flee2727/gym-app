-- Disposable database only: all test records are rolled back.
-- Proves the AI budget exists and is service-role only, and that verified
-- minors cannot grant optional health or AI transfer consent.
begin;

insert into public.gym_settings(kvkk_notice, kvkk_notice_version, membership_contract_text, membership_contract_version)
values (repeat('KVKK ', 30), 'v1', repeat('Contract ', 30), 'v1');

insert into auth.users(id,email,raw_user_meta_data) values
 ('00000000-0000-4000-8300-000000000001','ai-owner@example.invalid','{}'),
 ('00000000-0000-4000-8300-000000000002','ai-adult@example.invalid','{}'),
 ('00000000-0000-4000-8300-000000000003','ai-minor@example.invalid','{}'),
 ('00000000-0000-4000-8300-000000000004','ai-unverified@example.invalid','{}'),
 ('00000000-0000-4000-8300-000000000005','ai-pt@example.invalid','{}');
update public.profiles set role='owner' where id='00000000-0000-4000-8300-000000000001';
update public.profiles set role='pt' where id='00000000-0000-4000-8300-000000000005';
update public.profiles set birth_date=(current_date-interval '30 years')::date
  where id='00000000-0000-4000-8300-000000000002';
update public.profiles set birth_date=(current_date-interval '15 years')::date
  where id='00000000-0000-4000-8300-000000000003';
insert into public.age_verification(user_id,verified_birth_date,verified_by)
values ('00000000-0000-4000-8300-000000000002',(current_date-interval '30 years')::date,
        '00000000-0000-4000-8300-000000000001');
insert into public.age_verification(user_id,verified_birth_date,verified_by,guardian_verified_at)
values ('00000000-0000-4000-8300-000000000003',(current_date-interval '15 years')::date,
        '00000000-0000-4000-8300-000000000001',now());
insert into public.pt_assignments(staff_id,member_id,staff_role,active)
values ('00000000-0000-4000-8300-000000000005','00000000-0000-4000-8300-000000000002','pt',true),
       ('00000000-0000-4000-8300-000000000005','00000000-0000-4000-8300-000000000003','pt',true);
insert into public.consents(member_id,consent_kind,version,accepted,accepted_at)
values ('00000000-0000-4000-8300-000000000002','health_data','v1.1',true,now()),
       ('00000000-0000-4000-8300-000000000003','health_data','v1.1',true,now());

do $$
declare
  owner_id uuid := '00000000-0000-4000-8300-000000000001';
  adult_id uuid := '00000000-0000-4000-8300-000000000002';
  minor_id uuid := '00000000-0000-4000-8300-000000000003';
  unverified_id uuid := '00000000-0000-4000-8300-000000000004';
  allowed boolean;
  i integer;
begin
  if to_regprocedure('public.reserve_ai_request(uuid,integer)') is null then
    raise exception 'AI budget function is missing; AI features fail closed';
  end if;
  if has_function_privilege('authenticated','public.reserve_ai_request(uuid,integer)','EXECUTE')
     or has_function_privilege('anon','public.reserve_ai_request(uuid,integer)','EXECUTE') then
    raise exception 'AI budget can be called by clients';
  end if;
  if has_table_privilege('authenticated','public.ai_request_budget','SELECT') then
    raise exception 'AI budget table is readable by clients';
  end if;

  -- Per-user hourly budget, service-role only.
  perform set_config('request.jwt.claim.role','service_role',true);
  perform set_config('request.jwt.claims', json_build_object('role', 'service_role')::text, true);
  set local role service_role;
  for i in 1..3 loop
    select public.reserve_ai_request(adult_id, 3) into allowed;
    if allowed is not true then
      raise exception 'AI budget rejected request % within the limit', i;
    end if;
  end loop;
  select public.reserve_ai_request(adult_id, 3) into allowed;
  if allowed is not false then
    raise exception 'AI budget allowed a request over the limit';
  end if;
  reset role;
  update public.ai_request_budget set window_started_at = now() - interval '2 hours'
  where user_id = adult_id;
  perform set_config('request.jwt.claim.role','service_role',true);
  perform set_config('request.jwt.claims', json_build_object('role', 'service_role')::text, true);
  set local role service_role;
  select public.reserve_ai_request(adult_id, 3) into allowed;
  reset role;
  if allowed is not true then
    raise exception 'AI budget did not reset after the window';
  end if;
  if (select request_count from public.ai_request_budget where user_id = adult_id) <> 1 then
    raise exception 'AI budget window reset kept the old count';
  end if;

  -- Verified adult can grant AI transfer consent.
  perform set_config('request.jwt.claim.sub', adult_id::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', adult_id::text, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.role', 'authenticated', true);
  set local role authenticated;
  perform public.set_ai_transfer_permission(true, 'v1');
  reset role;
  if (select accepted from public.ai_transfer_permissions where user_id = adult_id) is not true then
    raise exception 'verified adult AI consent was not recorded';
  end if;

  -- A verified adult can withdraw the AI transfer permission, and the
  -- withdrawal is audited so the member has a record of the change.
  perform set_config('request.jwt.claim.sub', adult_id::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', adult_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  perform public.set_ai_transfer_permission(false, 'v1');
  reset role;
  if (select accepted from public.ai_transfer_permissions where user_id = adult_id) is not false then
    raise exception 'verified adult AI consent withdrawal was not recorded';
  end if;
  if not exists (
    select 1 from public.audit_log
    where actor_id = adult_id and action = 'withdraw_ai_transfer'
  ) then
    raise exception 'AI consent withdrawal was not audited';
  end if;

  -- Guardian-verified minor cannot grant optional AI or health consent.
  perform set_config('request.jwt.claim.sub', minor_id::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', minor_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  begin
    perform public.set_ai_transfer_permission(true, 'v1');
    raise exception 'verified minor granted AI transfer consent';
  exception when insufficient_privilege then
    null;
  end;
  perform public.set_ai_transfer_permission(false, 'v1');
  reset role;
  if (select accepted from public.ai_transfer_permissions where user_id = minor_id) is not false then
    raise exception 'minor withdrawal was not recorded';
  end if;

  perform set_config('request.jwt.claim.sub', unverified_id::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', unverified_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  begin
    perform public.set_ai_transfer_permission(true, 'v1');
    raise exception 'unverified member granted AI transfer consent';
  exception when insufficient_privilege then
    null;
  end;
  reset role;

  -- Health consent is off for verified minors even with a stored acceptance row.
  perform set_config('request.jwt.claim.sub', adult_id::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', adult_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  if public.has_current_health_consent(adult_id) is not true then
    raise exception 'verified adult health consent was not honoured';
  end if;
  reset role;

  perform set_config('request.jwt.claim.sub', minor_id::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', minor_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  if public.has_current_health_consent(minor_id) is not false then
    raise exception 'verified minor still has health consent';
  end if;
  begin
    perform public.accept_member_nutrition_consent();
    raise exception 'verified minor accepted nutrition health consent';
  exception when insufficient_privilege then
    null;
  end;
  reset role;

  -- Onboarding health consent is adult-only; minors can still onboard without it.
  perform set_config('request.jwt.claim.sub', minor_id::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', minor_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  begin
    perform public.complete_member_onboarding(
      '{"sport_history":"none","heart_condition":"none"}'::jsonb,
      true, 'v1', 'v1', 'Test Minor');
    raise exception 'verified minor completed onboarding with health consent';
  exception when insufficient_privilege then
    null;
  end;
  perform public.complete_member_onboarding(
    '{"sport_history":"none"}'::jsonb, false, 'v1', 'v1', 'Test Minor');
  reset role;
  if (select answers->>'health_data_shared' from public.health_forms where member_id = minor_id) is distinct from 'false' then
    raise exception 'minor onboarding stored health data without consent';
  end if;

  -- Unverified members cannot consent to health processing during onboarding.
  perform set_config('request.jwt.claim.sub', unverified_id::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', unverified_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  begin
    perform public.complete_member_onboarding(
      '{"sport_history":"none","heart_condition":"none"}'::jsonb,
      true, 'v1', 'v1', 'Test Unverified');
    raise exception 'unverified member completed onboarding with health consent';
  exception when insufficient_privilege then
    null;
  end;
  reset role;

  -- A verified adult can consent and the health answer is stored.
  perform set_config('request.jwt.claim.sub', adult_id::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', adult_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  perform public.complete_member_onboarding(
    '{"sport_history":"none","heart_condition":"none"}'::jsonb,
    true, 'v1', 'v1', 'Test Adult');
  reset role;
  if (select answers->>'heart_condition' from public.health_forms where member_id = adult_id) is distinct from 'none' then
    raise exception 'verified adult onboarding did not store health answer';
  end if;

  -- Staff and owner cannot bypass the minor boundary.
  perform set_config('request.jwt.claim.sub', owner_id::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', owner_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  if public.has_current_health_consent(minor_id) is not false then
    raise exception 'owner read minor health consent as active';
  end if;
  if public.is_verified_adult(minor_id) is not false then
    raise exception 'owner sees verified minor as adult';
  end if;
  if public.is_verified_adult(adult_id) is not true then
    raise exception 'owner cannot read verified adult status';
  end if;
  reset role;

  -- Unrelated members cannot probe another member's age status.
  perform set_config('request.jwt.claim.sub', unverified_id::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', unverified_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  if public.is_verified_adult(adult_id) is not false then
    raise exception 'unrelated member can read another member age status';
  end if;
  reset role;

  -- Adult consent insertion path works once the stale acceptance is removed.
  delete from public.consents where member_id = adult_id;
  perform set_config('request.jwt.claim.sub', adult_id::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', adult_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  perform public.accept_member_nutrition_consent();
  if public.has_current_health_consent(adult_id) is not true then
    raise exception 'adult nutrition consent was not recorded';
  end if;
  if public.my_age_review_status() <> 'adult_review_recorded' then
    raise exception 'adult age status is wrong';
  end if;
  reset role;

  perform set_config('request.jwt.claim.sub', minor_id::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', minor_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  if public.my_age_review_status() <> 'guardian_review_recorded' then
    raise exception 'minor age status is wrong';
  end if;
  reset role;

  perform set_config('request.jwt.claim.sub', unverified_id::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', unverified_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  if public.my_age_review_status() <> 'pending' then
    raise exception 'unverified age status is wrong';
  end if;
  reset role;
end $$;

rollback;
