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
  ) then
    raise exception 'Clients have a write policy on notification_outbox';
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


  if not (select relrowsecurity from pg_class where oid='public.achievement_definitions'::regclass)
     or not (select relrowsecurity from pg_class where oid='public.member_achievements'::regclass) then
    raise exception 'Achievement tables must have RLS enabled';
  end if;
  if has_table_privilege('authenticated','public.member_achievements','INSERT')
     or has_table_privilege('authenticated','public.member_achievements','UPDATE')
     or has_table_privilege('authenticated','public.member_achievements','DELETE') then
    raise exception 'Members must not directly award or modify achievements';
  end if;
  if has_table_privilege('anon','public.achievement_definitions','SELECT')
     or has_table_privilege('anon','public.member_achievements','SELECT') then
    raise exception 'Anonymous users must not read achievement records';
  end if;
  if has_function_privilege('anon','public.evaluate_member_achievements()','EXECUTE') then
    raise exception 'Anonymous users must not evaluate member achievements';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='evaluate_member_achievements' and p.prosecdef
      and pg_get_functiondef(p.oid) like '%auth.uid()%'
  ) then
    raise exception 'Achievement awards must be server-calculated for the signed-in member';
  end if;
  if not (select relrowsecurity from pg_class where oid='public.owner_applications'::regclass) then
    raise exception 'Owner applications must have RLS enabled';
  end if;
  if has_table_privilege('anon','public.owner_applications','SELECT')
     or has_table_privilege('anon','public.owner_applications','INSERT')
     or has_table_privilege('authenticated','public.owner_applications','INSERT')
     or has_table_privilege('authenticated','public.owner_applications','UPDATE')
     or has_table_privilege('authenticated','public.owner_applications','DELETE') then
    raise exception 'Applicants must submit through the validated owner application RPC only';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='submit_owner_application'
      and p.prosecdef
      and has_function_privilege('anon', p.oid, 'EXECUTE')
  ) then
    raise exception 'Validated owner application RPC must be available without granting table writes';
  end if;
  if not exists (
    select 1 from pg_indexes
    where schemaname='public' and tablename='owner_applications'
      and indexdef like '%UNIQUE%' and indexdef like '%approved%'
  ) then
    raise exception 'Single approved salon owner constraint is missing';
  end if;

end;$$;

-- Shared staff directory, PT/dietitian assignment, and opt-in strength league.
do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname='public' and tablename='profiles'
      and policyname='profiles_select_staff_member_directory'
      and cmd='SELECT'
  ) then
    raise exception 'Shared member directory policy is missing';
  end if;
  if not exists (
    select 1 from pg_policies
    where schemaname='public' and tablename='workout_programs'
      and policyname='workout_programs_pt_manage'
      and coalesce(with_check,'') like '%current_app_role%'
  ) then
    raise exception 'PT-wide workout program policy is missing';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='owner_set_staff_role'
      and p.prosecdef and pg_get_functiondef(p.oid) like '%current_app_role%'
  ) then
    raise exception 'Owner-only staff authorization RPC is missing';
  end if;
  if has_function_privilege('anon','public.owner_set_staff_role(uuid,public.app_role)','EXECUTE') then
    raise exception 'Anonymous users must not authorize staff roles';
  end if;
  if not exists (
    select 1 from pg_policies
    where schemaname='public' and tablename='nutrition_plans'
      and policyname='nutrition_plans_dietitian_manage'
      and coalesce(with_check,'') like '%current_app_role%'
  ) then
    raise exception 'Dietitian-wide nutrition plan policy is missing';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='create_individual_nutrition_plan'
      and p.prosecdef
      and pg_get_functiondef(p.oid) like '%current_app_role%'
      and pg_get_functiondef(p.oid) not like '%has_active_assignment%'
  ) then
    raise exception 'Dietitian plan RPC must authorize by role for gym-wide assignment';
  end if;
  if not (select relrowsecurity from pg_class where oid='public.member_leaderboard_settings'::regclass) then
    raise exception 'Strength league settings must have RLS enabled';
  end if;
  if has_table_privilege('anon','public.member_leaderboard_settings','SELECT')
     or has_table_privilege('anon','public.member_leaderboard_settings','INSERT')
     or has_table_privilege('anon','public.member_leaderboard_settings','UPDATE')
     or has_table_privilege('anon','public.member_leaderboard_settings','DELETE') then
    raise exception 'Anonymous users must not access strength league settings';
  end if;
  if has_function_privilege('anon','public.get_member_strength_leaderboard(uuid,integer)','EXECUTE') then
    raise exception 'Anonymous users must not access the strength leaderboard';
  end if;
  if has_function_privilege('authenticated','public.get_member_strength_leaderboard(uuid,integer)','EXECUTE') then
    raise exception 'Legacy strength comparison must not be callable by clients';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='get_member_strength_leaderboard'
      and p.prosecdef and pg_get_functiondef(p.oid) like '%show_strength%'
  ) then
    raise exception 'Strength leaderboard must expose only opt-in pseudonymous records';
  end if;
  if not exists (
    select 1 from pg_policies
    where schemaname='public' and tablename='health_forms'
      and cmd in ('SELECT','ALL')
      and coalesce(qual,'') like '%has_active_assignment%'
  ) then
    raise exception 'Health form access must remain assignment-scoped';
  end if;
end;
$$;


-- Platform owner application review must be JWT-claim gated and cannot be called anonymously.
do $$
begin
  if has_function_privilege('anon','public.platform_admin_list_owner_applications()','EXECUTE')
     or has_function_privilege('anon','public.platform_admin_review_owner_application(uuid,text,text)','EXECUTE') then
    raise exception 'Anonymous users must not call platform owner-review RPCs';
  end if;
  if not has_function_privilege('authenticated','public.platform_admin_list_owner_applications()','EXECUTE')
     or not has_function_privilege('authenticated','public.platform_admin_review_owner_application(uuid,text,text)','EXECUTE') then
    raise exception 'Authenticated callers must reach claim-checked review RPCs';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='platform_admin_list_owner_applications'
      and p.prosecdef
      and pg_get_functiondef(p.oid) like '%platform_admin%'
      and pg_get_functiondef(p.oid) like '%auth.uid()%'
  ) then
    raise exception 'Application listing must enforce the trusted platform_admin JWT claim';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='platform_admin_review_owner_application'
      and p.prosecdef
      and lower(pg_get_functiondef(p.oid)) like '%platform_admin%'
      and lower(pg_get_functiondef(p.oid)) like '%for update%'
      and lower(pg_get_functiondef(p.oid)) like '%email_confirmed_at%'
  ) then
    raise exception 'Owner review must enforce admin claim, pending row lock and verified email';
  end if;
end;
$$;


-- Exercise the platform-review RPC with forged/non-admin and trusted admin JWT claims.
do $$
declare
  test_application_id uuid := 'f2dfe19a-1c76-4c6f-a2f2-4c16ef71b9b1';
  listed_count integer;
  rejected_status text;
begin
  insert into public.owner_applications(
    id, applicant_name, email, gym_name, gym_address, gym_phone
  ) values (
    test_application_id, 'CI Platform Review', 'ci-owner-review@example.invalid',
    'CI Test Gym', 'CI Test Address, Gaziantep', '+900000000000'
  );

  perform set_config('request.jwt.claims',
    jsonb_build_object(
      'sub', 'f2dfe19a-1c76-4c6f-a2f2-4c16ef71b9b2',
      'role', 'authenticated',
      'app_metadata', jsonb_build_object('platform_admin', false)
    )::text, true);

  begin
    perform public.platform_admin_list_owner_applications();
    raise exception 'Non-admin JWT unexpectedly listed owner applications';
  exception when insufficient_privilege then
    null;
  end;

  begin
    perform public.platform_admin_review_owner_application(
      test_application_id, 'rejected', 'CI test'
    );
    raise exception 'Non-admin JWT unexpectedly reviewed an owner application';
  exception when insufficient_privilege then
    null;
  end;

  perform set_config('request.jwt.claims',
    jsonb_build_object(
      'sub', 'f2dfe19a-1c76-4c6f-a2f2-4c16ef71b9b3',
      'role', 'authenticated',
      'app_metadata', jsonb_build_object('platform_admin', true)
    )::text, true);

  select count(*) into listed_count
  from public.platform_admin_list_owner_applications()
  where id = test_application_id;
  if listed_count <> 1 then
    raise exception 'Trusted platform admin could not list the pending application';
  end if;

  begin
    perform public.platform_admin_review_owner_application(
      test_application_id, 'rejected', null
    );
    raise exception 'Rejection without a reason unexpectedly succeeded';
  exception when invalid_parameter_value then
    null;
  end;

  perform public.platform_admin_review_owner_application(
    test_application_id, 'rejected', 'CI rejection reason'
  );

  select status into rejected_status
  from public.owner_applications where id = test_application_id;
  if rejected_status <> 'rejected' then
    raise exception 'Platform admin rejection did not update application status';
  end if;

  delete from public.owner_applications where id = test_application_id;
  perform set_config('request.jwt.claims', '{}', true);
end;
$$;


-- Assignment date windows and helper execution are restricted to signed-in users.
do $$
begin
  if not exists (
    select 1 from information_schema.columns
    where table_schema='public' and table_name='pt_assignments' and column_name='starts_on'
  ) or not exists (
    select 1 from information_schema.columns
    where table_schema='public' and table_name='pt_assignments' and column_name='ends_on'
  ) then
    raise exception 'PT/dietitian assignment validity dates are missing';
  end if;
  if has_function_privilege('anon','public.has_active_assignment(uuid,public.app_role[])','EXECUTE') then
    raise exception 'Anonymous users must not execute the assignment authorization helper';
  end if;
  if not has_function_privilege('authenticated','public.has_active_assignment(uuid,public.app_role[])','EXECUTE') then
    raise exception 'Authenticated RLS policies and staff must be able to use the assignment helper';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='has_active_assignment'
      and pg_get_functiondef(p.oid) like '%starts_on%'
      and pg_get_functiondef(p.oid) like '%ends_on%'
  ) then
    raise exception 'Assignment authorization does not enforce validity dates';
  end if;
end;
$$;

-- Member self check-in is an authenticated, member-only RPC; no direct check-in writes.
do $$
begin
  if has_function_privilege('anon','public.member_checkin()','EXECUTE') then
    raise exception 'Anonymous users must not execute member self check-in';
  end if;
  if not has_function_privilege('authenticated','public.member_checkin()','EXECUTE') then
    raise exception 'Authenticated members must be able to call member self check-in';
  end if;
  if has_table_privilege('authenticated','public.checkins','INSERT') then
    raise exception 'Members must create check-ins through the validated RPC only';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='member_checkin'
      and p.prosecdef
      and pg_get_functiondef(p.oid) like '%current_app_role%'
      and pg_get_functiondef(p.oid) like '%No valid active membership%'
  ) then
    raise exception 'Member self check-in must validate role and active membership';
  end if;
end;
$$;

-- Exercise catalogue and PT/member messaging access boundaries.
do $$
begin
  if not (select relrowsecurity from pg_class where oid='public.exercises'::regclass) then
    raise exception 'Exercise catalogue must have RLS enabled';
  end if;
  if not has_table_privilege('authenticated','public.exercises','SELECT') then
    raise exception 'Authenticated members must be able to read the exercise catalogue';
  end if;
  if (select count(*) from public.exercises) < 90 then
    raise exception 'The shared exercise catalogue seed is incomplete';
  end if;
  if not (select relrowsecurity from pg_class where oid='public.workout_logs'::regclass) then
    raise exception 'Workout logs must keep RLS enabled';
  end if;

  if not (select relrowsecurity from pg_class where oid='public.pt_member_messages'::regclass) then
    raise exception 'PT/member messages must have RLS enabled';
  end if;
  if not has_table_privilege('authenticated','public.pt_member_messages','SELECT')
     or has_table_privilege('authenticated','public.pt_member_messages','INSERT')
     or has_table_privilege('authenticated','public.pt_member_messages','UPDATE')
     or has_table_privilege('authenticated','public.pt_member_messages','DELETE')
     or has_table_privilege('anon','public.pt_member_messages','SELECT')
     or has_table_privilege('anon','public.pt_member_messages','INSERT')
     or has_table_privilege('anon','public.pt_member_messages','UPDATE')
     or has_table_privilege('anon','public.pt_member_messages','DELETE') then
    raise exception 'Chat rows must be read-only to authenticated clients and unavailable to anon';
  end if;

  if has_function_privilege('anon','public.get_pt_message_contacts()','EXECUTE')
     or has_function_privilege('anon','public.send_pt_member_message(uuid,uuid,text)','EXECUTE')
     or has_function_privilege('anon','public.mark_pt_member_messages_read(uuid,uuid)','EXECUTE')
     or has_function_privilege('anon','public.pt_message_has_active_membership(uuid)','EXECUTE') then
    raise exception 'Anonymous callers must not execute PT/member messaging RPCs';
  end if;
  if not has_function_privilege('authenticated','public.get_pt_message_contacts()','EXECUTE')
     or not has_function_privilege('authenticated','public.send_pt_member_message(uuid,uuid,text)','EXECUTE')
     or not has_function_privilege('authenticated','public.mark_pt_member_messages_read(uuid,uuid)','EXECUTE') then
    raise exception 'Authenticated participants must be able to call the scoped messaging RPCs';
  end if;

  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='send_pt_member_message'
      and p.prosecdef and pg_get_functiondef(p.oid) like '%pt_message_has_active_membership%'
      and pg_get_functiondef(p.oid) like '%pt_assignments%'
      and pg_get_functiondef(p.oid) like '%auth.uid%'
  ) then
    raise exception 'Sending messages must enforce authenticated identity, membership and PT assignment';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='mark_pt_member_messages_read'
      and p.prosecdef and pg_get_functiondef(p.oid) like '%pt_message_has_active_membership%'
      and pg_get_functiondef(p.oid) like '%pt_assignments%'
      and pg_get_functiondef(p.oid) like '%auth.uid%'
  ) then
    raise exception 'Read receipts must enforce authenticated identity, membership and PT assignment';
  end if;
  if has_function_privilege('anon','public.owner_create_freeze_request(uuid,date,date,text)','EXECUTE')
     or not has_function_privilege('authenticated','public.owner_create_freeze_request(uuid,date,date,text)','EXECUTE') then
    raise exception 'Owner freeze request creation RPC must be authenticated-only';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='owner_create_freeze_request'
      and p.prosecdef
      and pg_get_functiondef(p.oid) like '%current_app_role%'
      and pg_get_functiondef(p.oid) like '%freeze_limit_days%'
      and pg_get_functiondef(p.oid) like '%audit_log%'
  ) then
    raise exception 'Owner freeze request creation must enforce owner role, freeze limits and audit changes';
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname='supabase_realtime'
      and schemaname='public'
      and tablename='pt_member_messages'
  ) then
    raise exception 'PT/member messages must be included in Supabase Realtime publication';
  end if;
end;
$$;


-- Edge Functions use the server-only service_role key for these exact operations.
do $$
begin
  if not has_table_privilege('service_role','public.memberships','SELECT') then
    raise exception 'QR gateway service role must read membership status';
  end if;
  if not has_table_privilege('service_role','public.qr_tokens','SELECT')
     or not has_table_privilege('service_role','public.qr_tokens','INSERT')
     or not has_table_privilege('service_role','public.qr_tokens','UPDATE') then
    raise exception 'QR gateway service role token operations are incomplete';
  end if;
  if not has_table_privilege('service_role','public.checkins','SELECT')
     or not has_table_privilege('service_role','public.checkins','INSERT') then
    raise exception 'QR gateway service role check-in access is incomplete';
  end if;
  if not has_table_privilege('service_role','public.meal_analyses','SELECT')
     or not has_table_privilege('service_role','public.meal_analyses','INSERT')
     or not has_table_privilege('service_role','public.meal_analyses','UPDATE') then
    raise exception 'Meal analysis service role upsert access is incomplete';
  end if;
  if not (select relrowsecurity from pg_class where oid='public.qr_tokens'::regclass) then
    raise exception 'QR token storage must have RLS enabled';
  end if;
  if has_table_privilege('anon','public.qr_tokens','SELECT')
     or has_table_privilege('anon','public.qr_tokens','INSERT')
     or has_table_privilege('anon','public.qr_tokens','UPDATE')
     or has_table_privilege('anon','public.qr_tokens','DELETE')
     or has_table_privilege('authenticated','public.qr_tokens','SELECT')
     or has_table_privilege('authenticated','public.qr_tokens','INSERT')
     or has_table_privilege('authenticated','public.qr_tokens','UPDATE')
     or has_table_privilege('authenticated','public.qr_tokens','DELETE') then
    raise exception 'QR tokens must remain unavailable to client roles';
  end if;
end;
$$;

-- PT salon presence and PT self-assignment remain authenticated, role-scoped paths.
do $$
begin
  if not (select relrowsecurity from pg_class where oid='public.staff_presence'::regclass) then
    raise exception 'PT salon presence must have RLS enabled';
  end if;
  if has_table_privilege('anon','public.staff_presence','SELECT')
     or has_table_privilege('anon','public.staff_presence','INSERT')
     or has_table_privilege('anon','public.staff_presence','UPDATE')
     or has_table_privilege('anon','public.staff_presence','DELETE') then
    raise exception 'Anonymous users must not access staff presence';
  end if;
  if has_table_privilege('authenticated','public.staff_presence','INSERT')
     or has_table_privilege('authenticated','public.staff_presence','UPDATE')
     or has_table_privilege('authenticated','public.staff_presence','DELETE') then
    raise exception 'PT presence changes must use scoped check-in/out RPCs';
  end if;
  if has_function_privilege('anon','public.pt_check_in()','EXECUTE')
     or has_function_privilege('anon','public.pt_check_out()','EXECUTE') then
    raise exception 'Anonymous users must not mark PT salon presence';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='pt_check_in' and p.prosecdef
      and pg_get_functiondef(p.oid) like '%current_app_role%'
  ) or not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='pt_check_out' and p.prosecdef
      and pg_get_functiondef(p.oid) like '%current_app_role%'
  ) then
    raise exception 'PT presence RPCs must enforce the authenticated PT role';
  end if;
  if not exists (
    select 1 from pg_policies
    where schemaname='public' and tablename='pt_assignments'
      and policyname='pt_self_assign_active_member_insert'
      and cmd='INSERT'
      and coalesce(with_check,'') like '%current_app_role%'
      and coalesce(with_check,'') like '%memberships%'
  ) then
    raise exception 'PT self-assignment must be restricted to active members and PT role';
  end if;
  if not exists (
    select 1 from pg_policies
    where schemaname='public' and tablename='pt_assignments'
      and policyname='pt_self_assign_active_member_update'
      and cmd='UPDATE'
      and coalesce(qual,'') like '%auth.uid%'
      and coalesce(with_check,'') like '%memberships%'
  ) then
    raise exception 'PT self-assignment upsert must remain scoped to the signed-in PT';
  end if;
end;
$$;

-- Salon toplulugu, etkinlikler, katilim ve PT gorusme talepleri.
do $$
begin
  if not (select relrowsecurity from pg_class where oid='public.community_messages'::regclass)
     or not (select relrowsecurity from pg_class where oid='public.community_events'::regclass)
     or not (select relrowsecurity from pg_class where oid='public.community_event_attendees'::regclass) then
    raise exception 'Community tables must have RLS enabled';
  end if;
  if has_table_privilege('anon','public.community_messages','SELECT')
     or has_table_privilege('anon','public.community_messages','INSERT')
     or has_table_privilege('anon','public.community_events','SELECT')
     or has_table_privilege('anon','public.community_events','INSERT')
     or has_table_privilege('anon','public.community_event_attendees','SELECT')
     or has_table_privilege('anon','public.community_event_attendees','INSERT') then
    raise exception 'Anonymous users must not access community data';
  end if;
  if has_table_privilege('authenticated','public.community_messages','SELECT')
     or has_table_privilege('authenticated','public.community_messages','INSERT')
     or has_table_privilege('authenticated','public.community_messages','UPDATE')
     or has_table_privilege('authenticated','public.community_messages','DELETE')
     or exists (
       select 1 from pg_policies where schemaname='public'
         and tablename='community_messages'
     ) then
    raise exception 'Shared salon chat must remain disabled for authenticated clients';
  end if;
  if not exists (
    select 1 from pg_policies where schemaname='public'
      and tablename='community_events' and policyname='community_events_staff_create'
      and cmd='INSERT'
  ) then
    raise exception 'Only authorized staff may create community events';
  end if;
  if not exists (
    select 1 from pg_policies where schemaname='public'
      and tablename='community_event_attendees' and policyname='community_event_attendees_join_self'
      and cmd='INSERT' and coalesce(with_check,'') like '%auth.uid%'
  ) then
    raise exception 'Event registration must be self-service and identity-bound';
  end if;
  if not exists (
    select 1 from pg_trigger where tgname='community_event_capacity_guard' and not tgisinternal
  ) then
    raise exception 'Atomic event capacity guard is missing';
  end if;
  if has_function_privilege('anon','public.community_prepare_message()','EXECUTE')
     or has_function_privilege('authenticated','public.community_prepare_message()','EXECUTE')
     or has_function_privilege('anon','public.community_notify_message()','EXECUTE')
     or has_function_privilege('authenticated','public.community_notify_message()','EXECUTE')
     or has_function_privilege('anon','public.community_notify_event()','EXECUTE')
     or has_function_privilege('authenticated','public.community_notify_event()','EXECUTE')
     or has_function_privilege('anon','public.community_notify_rsvp()','EXECUTE')
     or has_function_privilege('authenticated','public.community_notify_rsvp()','EXECUTE')
     or has_function_privilege('anon','public.community_guard_event_capacity()','EXECUTE')
     or has_function_privilege('authenticated','public.community_guard_event_capacity()','EXECUTE') then
    raise exception 'Trigger-only community SECURITY DEFINER functions must not be callable through the Data API';
  end if;
  if has_table_privilege('authenticated','public.notification_outbox','INSERT')
     or has_table_privilege('authenticated','public.notification_outbox','UPDATE')
     or has_table_privilege('authenticated','public.notification_outbox','DELETE') then
    raise exception 'Community notifications must be queued by trusted database triggers, not client writes';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='member_request_pt_appointment'
      and p.prosecdef and pg_get_functiondef(p.oid) like '%a.starts_on <= appointment_start::date%'
      and pg_get_functiondef(p.oid) like '%m.status%'
  ) then
    raise exception 'PT meeting request RPC must enforce valid assignment dates and active membership';
  end if;
  if exists (
    select 1 from pg_publication_tables
    where pubname='supabase_realtime' and schemaname='public'
      and tablename='community_messages'
  ) then
    raise exception 'Shared salon chat must not be included in Supabase Realtime publication';
  end if;
end;
$$;

-- Community event date, capacity, attendee identity and PT request boundaries.
do $$
begin
  if not (select relrowsecurity from pg_class where oid='public.community_messages'::regclass)
     or not (select relrowsecurity from pg_class where oid='public.community_events'::regclass)
     or not (select relrowsecurity from pg_class where oid='public.community_event_attendees'::regclass) then
    raise exception 'Community tables must have RLS enabled';
  end if;
  if has_table_privilege('anon','public.community_messages','SELECT')
     or has_table_privilege('anon','public.community_messages','INSERT')
     or has_table_privilege('anon','public.community_events','SELECT')
     or has_table_privilege('anon','public.community_events','INSERT')
     or has_table_privilege('anon','public.community_event_attendees','SELECT')
     or has_table_privilege('anon','public.community_event_attendees','INSERT') then
    raise exception 'Anonymous users must not access community data';
  end if;
  if has_table_privilege('authenticated','public.community_messages','SELECT')
     or has_table_privilege('authenticated','public.community_messages','INSERT')
     or has_table_privilege('authenticated','public.community_messages','UPDATE')
     or has_table_privilege('authenticated','public.community_messages','DELETE')
     or exists (
       select 1 from pg_policies where schemaname='public'
         and tablename='community_messages'
     ) then
    raise exception 'Shared salon chat must remain disabled for authenticated clients';
  end if;
  if not exists (
    select 1 from pg_policies where schemaname='public'
      and tablename='community_events' and policyname='community_events_staff_create'
      and cmd='INSERT'
  ) then
    raise exception 'Only authorized staff may create community events';
  end if;
  if not exists (
    select 1 from pg_policies where schemaname='public'
      and tablename='community_event_attendees' and policyname='community_event_attendees_join_self'
      and cmd='INSERT' and coalesce(with_check,'') like '%auth.uid%'
  ) then
    raise exception 'Event registration must be self-service and identity-bound';
  end if;
  if not exists (
    select 1 from pg_trigger where tgname='community_event_capacity_guard' and not tgisinternal
  ) or not exists (
    select 1 from pg_trigger where tgname='community_event_dates_guard' and not tgisinternal
  ) or not exists (
    select 1 from pg_trigger where tgname='community_event_attendee_prepare' and not tgisinternal
  ) then
    raise exception 'Community event date, capacity and attendee identity triggers are required';
  end if;
  if has_function_privilege('anon','public.community_prepare_message()','EXECUTE')
     or has_function_privilege('authenticated','public.community_prepare_message()','EXECUTE')
     or has_function_privilege('anon','public.community_notify_message()','EXECUTE')
     or has_function_privilege('authenticated','public.community_notify_message()','EXECUTE')
     or has_function_privilege('anon','public.community_notify_event()','EXECUTE')
     or has_function_privilege('authenticated','public.community_notify_event()','EXECUTE')
     or has_function_privilege('anon','public.community_notify_rsvp()','EXECUTE')
     or has_function_privilege('authenticated','public.community_notify_rsvp()','EXECUTE')
     or has_function_privilege('anon','public.community_guard_event_capacity()','EXECUTE')
     or has_function_privilege('authenticated','public.community_guard_event_capacity()','EXECUTE')
     or has_function_privilege('anon','public.community_prepare_attendee()','EXECUTE')
     or has_function_privilege('authenticated','public.community_prepare_attendee()','EXECUTE')
     or has_function_privilege('anon','public.community_guard_event_dates()','EXECUTE')
     or has_function_privilege('authenticated','public.community_guard_event_dates()','EXECUTE') then
    raise exception 'Trigger-only community functions must not be callable through the Data API';
  end if;
  if has_table_privilege('authenticated','public.notification_outbox','INSERT')
     or has_table_privilege('authenticated','public.notification_outbox','UPDATE')
     or has_table_privilege('authenticated','public.notification_outbox','DELETE') then
    raise exception 'Community notifications must be queued by trusted database triggers, not client writes';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='member_request_pt_appointment'
      and p.prosecdef and pg_get_functiondef(p.oid) like '%a.starts_on <= appointment_start::date%'
      and pg_get_functiondef(p.oid) like '%m.status%'
  ) then
    raise exception 'PT meeting request RPC must enforce valid assignment dates and active membership';
  end if;
  if exists (
    select 1 from pg_publication_tables
    where pubname='supabase_realtime' and schemaname='public'
      and tablename='community_messages'
  ) then
    raise exception 'Shared salon chat must not be included in Supabase Realtime publication';
  end if;
end;
$$;

-- Public pricing is exposed through a narrow read-only RPC, never direct table access.
do $$
begin
  if not has_function_privilege('anon','public.get_public_membership_catalogue()','EXECUTE') then
    raise exception 'Anonymous visitors must be able to read the public membership catalogue';
  end if;
  if has_table_privilege('anon','public.membership_packages','SELECT')
     or has_table_privilege('anon','public.gym_settings','SELECT') then
    raise exception 'Anonymous visitors must not receive direct table access for public pricing';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='get_public_membership_catalogue'
      and p.prosecdef
  ) then
    raise exception 'Public catalogue must use a narrowly scoped SECURITY DEFINER function';
  end if;
end;
$$;

-- Regression checks for public SECURITY DEFINER RPC exposure and removed salon chat.
do $$
begin
  if has_function_privilege('anon','public.current_app_role()','EXECUTE')
     or has_function_privilege('anon','public.is_owner()','EXECUTE') then
    raise exception 'Anonymous users must not execute role/owner helper RPCs';
  end if;
  if not has_function_privilege('authenticated','public.current_app_role()','EXECUTE')
     or not has_function_privilege('authenticated','public.is_owner()','EXECUTE') then
    raise exception 'Authenticated RLS role helpers must remain executable';
  end if;
  if has_function_privilege('anon','public.community_guard_event_capacity()','EXECUTE')
     or has_function_privilege('authenticated','public.community_guard_event_capacity()','EXECUTE')
     or has_function_privilege('anon','public.community_guard_event_dates()','EXECUTE')
     or has_function_privilege('authenticated','public.community_guard_event_dates()','EXECUTE')
     or has_function_privilege('anon','public.community_notify_event()','EXECUTE')
     or has_function_privilege('authenticated','public.community_notify_event()','EXECUTE')
     or has_function_privilege('anon','public.community_notify_rsvp()','EXECUTE')
     or has_function_privilege('authenticated','public.community_notify_rsvp()','EXECUTE')
     or has_function_privilege('anon','public.community_prepare_attendee()','EXECUTE')
     or has_function_privilege('authenticated','public.community_prepare_attendee()','EXECUTE')
     or has_function_privilege('anon','public.enqueue_appointment_notification()','EXECUTE')
     or has_function_privilege('authenticated','public.enqueue_appointment_notification()','EXECUTE')
     or has_function_privilege('anon','public.enqueue_booking_notification()','EXECUTE')
     or has_function_privilege('authenticated','public.enqueue_booking_notification()','EXECUTE')
     or has_function_privilege('anon','public.enqueue_freeze_review_notification()','EXECUTE')
     or has_function_privilege('authenticated','public.enqueue_freeze_review_notification()','EXECUTE')
     or has_function_privilege('anon','public.guard_class_booking_capacity()','EXECUTE')
     or has_function_privilege('authenticated','public.guard_class_booking_capacity()','EXECUTE')
     or has_function_privilege('anon','public.handle_new_auth_user()','EXECUTE')
     or has_function_privilege('authenticated','public.handle_new_auth_user()','EXECUTE') then
    raise exception 'Trigger-only SECURITY DEFINER functions must not be directly executable by API roles';
  end if;
  if not has_function_privilege('anon','public.get_public_membership_catalogue()','EXECUTE')
     or not has_function_privilege('anon','public.submit_owner_application(text,text,text,text,text,text)','EXECUTE') then
    raise exception 'Intentionally public catalogue and owner-application RPCs must remain available';
  end if;
  if has_table_privilege('anon','public.community_messages','SELECT')
     or has_table_privilege('authenticated','public.community_messages','SELECT')
     or has_table_privilege('anon','public.community_messages','INSERT')
     or has_table_privilege('authenticated','public.community_messages','INSERT') then
    raise exception 'Shared salon group chat must remain inaccessible';
  end if;
  if exists (
    select 1 from pg_publication_tables
    where pubname='supabase_realtime' and schemaname='public'
      and tablename='community_messages'
  ) then
    raise exception 'Shared salon chat must remain excluded from Realtime';
  end if;
  if not has_table_privilege('anon','public.exercises','SELECT')
     or has_table_privilege('anon','public.exercises','INSERT')
     or has_table_privilege('anon','public.exercises','UPDATE')
     or has_table_privilege('anon','public.exercises','DELETE') then
    raise exception 'Public exercise catalogue must remain read-only';
  end if;
  if exists (
    select 1 from pg_tables t
    join pg_class c on c.relname=t.tablename
    join pg_namespace n on n.oid=c.relnamespace and n.nspname=t.schemaname
    where t.schemaname='public' and not c.relrowsecurity
  ) then
    raise exception 'Every public table must have RLS enabled';
  end if;
end;
$$;

-- Weekly salon schedules: members may read only their own rows; client edits cannot alter ownership.
do $$
begin
  if not (select relrowsecurity from pg_class where oid='public.weekly_service_plans'::regclass)
    or has_table_privilege('anon','public.weekly_service_plans','SELECT')
    or has_column_privilege('authenticated','public.weekly_service_plans','created_by','INSERT')
    or has_column_privilege('authenticated','public.weekly_service_plans','member_id','UPDATE')
    or has_column_privilege('authenticated','public.weekly_service_plans','week_start','UPDATE')
    or not has_column_privilege('authenticated','public.weekly_service_plans','days','UPDATE')
    or not has_column_privilege('authenticated','public.weekly_service_plans','member_id','INSERT')
    or has_table_privilege('authenticated','public.weekly_service_plans','DELETE') then
    raise exception 'Weekly plan security boundary is invalid';
  end if;
end;
$$;

do $$
declare body text := pg_get_functiondef('public.create_individual_workout_program(uuid,text,date,jsonb)'::regprocedure);
begin
  if has_function_privilege('anon','public.create_individual_workout_program(uuid,text,date,jsonb)','EXECUTE')
    or not has_function_privilege('authenticated','public.create_individual_workout_program(uuid,text,date,jsonb)','EXECUTE')
    or body not like '%public.is_owner()%'
    or body not like '%public.has_active_assignment(target_member%'
    or body not like '%Target member account required%' then
    raise exception 'Workout assignment authorization is missing';
  end if;
end;
$$;

-- Persistent AI budget is inaccessible to all mobile clients.
do $$
begin
  if has_table_privilege('anon','public.ai_request_budget','SELECT') or
     has_table_privilege('authenticated','public.ai_request_budget','SELECT') or
     has_function_privilege('anon','public.reserve_ai_request(uuid)','EXECUTE') or
     has_function_privilege('authenticated','public.reserve_ai_request(uuid)','EXECUTE') or
     not has_function_privilege('service_role','public.reserve_ai_request(uuid)','EXECUTE') then
    raise exception 'AI usage budget permissions are unsafe';
  end if;
end $$;
