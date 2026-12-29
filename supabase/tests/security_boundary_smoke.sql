-- Run after all migrations against a Supabase test database as postgres.
-- This is a schema/security-boundary smoke test; it does not replace role-switched RLS integration tests.
do $$
begin
  if not (select relrowsecurity from pg_class where oid='public.staff_shifts'::regclass) then
    raise exception 'RLS is not enabled on staff_shifts';
  end if;
  if not (select relrowsecurity from pg_class where oid='public.staff_leave_requests'::regclass) then
    raise exception 'RLS is not enabled on staff_leave_requests';
  end if;
  if exists (
    select 1 from pg_policies
    where schemaname='public' and tablename in ('staff_shifts','staff_leave_requests')
      and (coalesce(qual,'') not like '%is_owner%' or coalesce(with_check,'') not like '%is_owner%')
  ) then
    raise exception 'A staff shift/leave policy is not owner-gated';
  end if;
  if not (select relrowsecurity from pg_class where oid='public.health_forms'::regclass) then
    raise exception 'RLS is not enabled on health_forms';
  end if;
  if not (select relrowsecurity from pg_class where oid='public.consents'::regclass) then
    raise exception 'RLS is not enabled on consents';
  end if;
  if not (select relrowsecurity from pg_class where oid='public.contracts'::regclass) then
    raise exception 'RLS is not enabled on contracts';
  end if;
  if not (select relrowsecurity from pg_class where oid='public.notification_outbox'::regclass) then
    raise exception 'RLS is not enabled on notification_outbox';
  end if;
  if has_table_privilege('authenticated','public.memberships','INSERT')
     or has_table_privilege('authenticated','public.memberships','UPDATE')
     or has_table_privilege('authenticated','public.memberships','DELETE') then
    raise exception 'Membership writes must go through audited server RPCs';
  end if;
  if has_table_privilege('authenticated','public.freeze_requests','UPDATE') then
    raise exception 'Freeze reviews must go through the audited owner RPC';
  end if;
  if has_table_privilege('authenticated','public.checkins','INSERT')
     or has_table_privilege('authenticated','public.checkins','UPDATE') then
    raise exception 'Authenticated clients must use the secure reception check-in RPCs';
  end if;
  if has_column_privilege('authenticated','public.profiles','birth_date','SELECT') then
    raise exception 'Birth date must not be exposed through the general profile directory';
  end if;
  if has_column_privilege('authenticated','public.profiles','role','UPDATE')
     or has_column_privilege('authenticated','public.profiles','birth_date','UPDATE')
     or has_table_privilege('authenticated','public.profiles','INSERT') then
    raise exception 'Members must not update profile roles or directly create profiles';
  end if;
  if has_function_privilege('anon','public.complete_member_onboarding(jsonb,boolean,text,text,text)','EXECUTE') then
    raise exception 'Anonymous users must not execute member onboarding RPC';
  end if;
  if has_table_privilege('authenticated','public.pt_appointments','INSERT') then
    raise exception 'Authenticated clients still have direct PT appointment INSERT privilege';
  end if;
  if exists (
    select 1 from pg_policies
    where schemaname='public' and tablename='notification_outbox'
      and cmd in ('INSERT','UPDATE','DELETE','ALL')
      and 'authenticated' = any(roles)
      and (coalesce(qual,'') not like '%is_owner%'
        or coalesce(with_check,'') not like '%is_owner%')
  ) then
    raise exception 'Only owner-gated writes are allowed on notification_outbox';
  end if;
  if exists (
    select 1 from pg_policies
    where schemaname='public' and tablename='health_forms'
      and cmd in ('SELECT','ALL')
      and coalesce(qual,'') like '%is_owner%'
  ) then
    raise exception 'Owner received direct health_forms SELECT access; use audited RPC only';
  end if;
  if has_table_privilege('authenticated','public.consents','INSERT') then
    raise exception 'Authenticated clients must not directly insert KVKK consent records';
  end if;
  if has_table_privilege('authenticated','public.contracts','INSERT') then
    raise exception 'Authenticated clients must not directly insert contract acceptance records';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='complete_member_onboarding' and p.prosecdef
  ) then
    raise exception 'Atomic onboarding RPC must be SECURITY DEFINER';
  end if;
  if not exists (
    select 1 from information_schema.columns
    where table_schema='public' and table_name='gym_settings' and column_name='kvkk_notice'
  ) then
    raise exception 'Owner-managed KVKK notice column is missing';
  end if;
  if not exists (
    select 1 from information_schema.columns
    where table_schema='public' and table_name='gym_settings'
      and column_name='membership_contract_text'
  ) then
    raise exception 'Owner-managed membership contract column is missing';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='member_mark_notification_read' and p.prosecdef
  ) then
    raise exception 'Recipient-scoped notification read RPC is missing';
  end if;
  if not exists (
    select 1 from information_schema.columns
    where table_schema='public' and table_name='notification_outbox' and column_name='read_at'
  ) then
    raise exception 'In-app notification read receipt column is missing';
  end if;
  if not exists (
    select 1 from information_schema.columns
    where table_schema='public' and table_name='notification_outbox' and column_name='priority'
  ) then
    raise exception 'Notification priority column is missing';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='owner_notification_status' and p.prosecdef
  ) then
    raise exception 'Owner notification status RPC is missing';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='owner_retry_notice' and p.prosecdef
  ) then
    raise exception 'Owner notification retry RPC is missing';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='member_has_active_pt' and p.prosecdef
  ) then
    raise exception 'Member nutrition assignment helper is missing';
  end if;
  if not exists (
    select 1 from pg_policies
    where schemaname='public' and tablename='freeze_requests'
      and cmd='SELECT' and 'authenticated' = any(roles)
      and coalesce(qual,'') like '%reception%'
  ) then
    raise exception 'Reception cannot read approved freezes';
  end if;
  if not exists (
    select 1 from pg_trigger where tgname='freeze_request_notification' and not tgisinternal
  ) then
    raise exception 'Freeze review notification trigger is missing';
  end if;
  if not exists (
    select 1 from pg_trigger where tgname='gym_settings_legal_version_guard' and not tgisinternal
  ) then
    raise exception 'Legal document version guard trigger is missing';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='owner_review_freeze_request' and p.prosecdef
  ) then
    raise exception 'Owner-only freeze review RPC is missing';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='owner_end_membership' and p.prosecdef
      and pg_get_functiondef(p.oid) like '%pg_advisory_xact_lock%'
  ) then
    raise exception 'Membership termination must serialize with assignment operations';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='owner_assign_membership' and p.prosecdef
      and pg_get_functiondef(p.oid) like '%pg_advisory_xact_lock%'
  ) then
    raise exception 'Membership assignment must serialize per member';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='owner_assign_membership' and p.prosecdef
  ) then
    raise exception 'Membership assignment RPC must be SECURITY DEFINER';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='owner_get_health_form' and p.prosecdef
  ) then
    raise exception 'Audited owner health-form RPC is missing';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='member_request_pt_appointment' and p.prosecdef
  ) then
    raise exception 'PT appointment request RPC must be SECURITY DEFINER';
  end if;
  if not exists (
    select 1 from pg_trigger where tgname='class_booking_capacity_guard' and not tgisinternal
  ) then
    raise exception 'Group class capacity trigger is missing';
  end if;

  -- Every client-facing read path must have SQL privileges as well as an RLS policy.
  if not has_column_privilege('authenticated','public.profiles','id','SELECT')
     or not has_column_privilege('authenticated','public.profiles','full_name','SELECT')
     or not has_table_privilege('authenticated','public.memberships','SELECT')
     or not has_table_privilege('authenticated','public.membership_packages','SELECT')
     or not has_table_privilege('authenticated','public.freeze_requests','SELECT')
     or not has_table_privilege('authenticated','public.announcements','SELECT')
     or not has_table_privilege('authenticated','public.workout_programs','SELECT')
     or not has_table_privilege('authenticated','public.meals','SELECT')
     or not has_table_privilege('authenticated','public.nutrition_plans','SELECT')
     or not has_table_privilege('authenticated','public.water_logs','SELECT')
     or not has_table_privilege('authenticated','public.consents','SELECT')
     or not has_table_privilege('authenticated','public.contracts','SELECT')
     or not has_table_privilege('authenticated','public.health_forms','SELECT') then
    raise exception 'A member-facing SELECT grant is missing';
  end if;
  if has_table_privilege('authenticated','public.consents','INSERT')
     or has_table_privilege('authenticated','public.contracts','INSERT')
     or has_table_privilege('authenticated','public.health_forms','INSERT')
     or has_table_privilege('authenticated','public.memberships','INSERT')
     or has_table_privilege('authenticated','public.memberships','UPDATE')
     or has_table_privilege('authenticated','public.freeze_requests','UPDATE')
     or has_table_privilege('authenticated','public.checkins','INSERT')
     or has_table_privilege('authenticated','public.pt_appointments','INSERT') then
    raise exception 'An RPC-only write boundary was weakened by table grants';
  end if;

  if has_table_privilege('anon','public.profiles','TRUNCATE')
     or has_table_privilege('authenticated','public.profiles','TRUNCATE')
     or has_table_privilege('anon','public.profiles','MAINTAIN')
     or has_table_privilege('authenticated','public.profiles','MAINTAIN') then
    raise exception 'Client roles must not have maintenance or truncate privileges';
  end if;

  if has_table_privilege('anon', 'public.push_devices', 'SELECT')
     or has_table_privilege('authenticated', 'public.push_devices', 'TRUNCATE')
     or has_table_privilege('authenticated', 'public.push_devices', 'INSERT')
     or has_table_privilege('authenticated', 'public.push_devices', 'UPDATE')
     or has_table_privilege('authenticated', 'public.push_devices', 'DELETE')
     or has_table_privilege('authenticated', 'public.push_devices', 'MAINTAIN')
     or not exists (
       select 1 from pg_class
       where oid = 'public.push_devices'::regclass and relrowsecurity
     ) then
    raise exception 'Push device writes must use the registration RPC boundary';
  end if;

  if has_table_privilege('authenticated', 'public.owner_applications', 'INSERT')
     or has_table_privilege('authenticated', 'public.owner_applications', 'UPDATE')
     or has_table_privilege('authenticated', 'public.owner_applications', 'DELETE')
     or has_table_privilege('authenticated', 'public.staff_presence', 'INSERT')
     or has_table_privilege('authenticated', 'public.staff_presence', 'UPDATE')
     or has_table_privilege('authenticated', 'public.staff_presence', 'DELETE') then
    raise exception 'Owner applications and staff presence writes must go through RPCs';
  end if;

  if has_function_privilege('anon', 'public.mark_group_class_attendance(uuid,text)', 'EXECUTE')
     or has_function_privilege('anon', 'public.platform_admin_review_owner_application(uuid,text,text)', 'EXECUTE')
     or has_function_privilege('anon', 'public.pt_check_in()', 'EXECUTE')
     or has_function_privilege('anon', 'public.pt_check_out()', 'EXECUTE')
     or has_function_privilege('anon', 'public.register_push_device(text,text,text)', 'EXECUTE')
     or has_function_privilege('anon', 'public.unregister_push_device(text)', 'EXECUTE') then
    raise exception 'Staff, platform review and push registration functions must require authentication';
  end if;

  if to_regprocedure('public.register_push_device(text,text)') is not null then
    raise exception 'The token-only push registration overload is a token takeover risk and must not exist';
  end if;

  if has_function_privilege('authenticated', 'public.reserve_ai_request(uuid,integer)', 'EXECUTE')
     or has_function_privilege('anon', 'public.reserve_ai_request(uuid,integer)', 'EXECUTE')
     or not has_function_privilege('service_role', 'public.reserve_ai_request(uuid,integer)', 'EXECUTE') then
    raise exception 'AI budget reservation must be service-role only';
  end if;

  if has_function_privilege('authenticated', 'public.claim_due_notifications(integer)', 'EXECUTE')
     or has_function_privilege('anon', 'public.claim_due_notifications(integer)', 'EXECUTE')
     or not has_function_privilege('service_role', 'public.claim_due_notifications(integer)', 'EXECUTE') then
    raise exception 'Push dispatch claims must be service-role only';
  end if;

end;
$$;

begin;

insert into auth.users (id, email) values
  ('f0000000-0000-4000-8000-000000000071', 'birth-date-member@example.invalid'),
  ('f0000000-0000-4000-8000-000000000072', 'birth-date-other@example.invalid');

set local role authenticated;

do $$
declare
  member constant uuid := 'f0000000-0000-4000-8000-000000000071';
  other_member constant uuid := 'f0000000-0000-4000-8000-000000000072';
begin
  perform set_config('request.jwt.claim.sub', member::text, true);
  if public.has_member_birth_date() then
    raise exception 'A new member skipped the birth-date step';
  end if;
  begin
    perform public.save_member_birth_date(current_date + 3);
    raise exception 'A future birth date was accepted';
  exception when invalid_parameter_value then
    null;
  end;
  perform public.save_member_birth_date(date '2000-09-15');
  perform public.save_member_birth_date(date '2010-09-15');
  if not public.has_member_birth_date() or public.my_age_review_status() <> 'pending' then
    raise exception 'A self-reported date did not save or was treated as verified';
  end if;
  perform set_config('request.jwt.claim.sub', other_member::text, true);
  if public.has_member_birth_date() then
    raise exception 'A member can see another member’s declaration status';
  end if;
end;
$$;

reset role;

do $$
begin
  if has_table_privilege('authenticated',
      'h2h_private.member_birth_date_declarations', 'SELECT')
     or has_table_privilege('authenticated',
      'h2h_private.member_birth_date_declarations', 'INSERT') then
    raise exception 'Members can directly access private birth-date declarations';
  end if;

  if not exists (
    select 1 from h2h_private.member_birth_date_declarations d
    join public.profiles p on p.id = d.member_id
    where d.member_id = 'f0000000-0000-4000-8000-000000000071'
      and d.birth_date = date '2000-09-15' and p.birth_date is null
  ) then
    raise exception 'The declaration replaced a verified date or the first submitted date';
  end if;
end;
$$;

rollback;
