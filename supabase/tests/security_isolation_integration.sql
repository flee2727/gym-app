-- Local CI only. Synthetic records are rolled back even if assertions fail.
\set ON_ERROR_STOP on
begin;

-- Enforce the API-wide anonymous allowlist, including column-level privileges.
do $$
declare r record;
begin
  for r in select c.oid, c.relname, c.relkind, c.relrowsecurity, c.reloptions
    from pg_class c join pg_namespace n on n.oid=c.relnamespace
    where n.nspname='public' and c.relkind in ('r','p','v','m')
  loop
    if r.relkind in ('r','p') and not r.relrowsecurity then
      raise exception 'Public relation has no RLS: %', r.relname;
    end if;
    if r.relname <> 'exercises' and has_any_column_privilege('anon',r.oid,'SELECT') then
      raise exception 'Unexpected anonymous read grant: %',r.relname;
    end if;
    if has_any_column_privilege('anon',r.oid,'INSERT,UPDATE')
      or has_table_privilege('anon',r.oid,'DELETE,TRUNCATE')
      or has_table_privilege('authenticated',r.oid,'TRUNCATE') then
      raise exception 'Unexpected anonymous write or client truncate grant: %',r.relname;
    end if;
    if r.relkind in ('v','m') and has_any_column_privilege('authenticated',r.oid,'SELECT')
       and not (r.relkind='v' and coalesce(r.reloptions,'{}'::text[]) @> array['security_invoker=true']) then
      raise exception 'Client-readable view may bypass RLS: %',r.relname;
    end if;
  end loop;
  if exists (select 1 from pg_proc where pronamespace='public'::regnamespace
      and prosecdef and has_function_privilege('anon',oid,'EXECUTE')
      and oid not in ('public.get_public_membership_catalogue()'::regprocedure,
                      'public.submit_owner_application(text,text,text,text,text,text)'::regprocedure)) then
    raise exception 'Unexpected publicly executable privileged function';
  end if;
  if exists(select 1 from storage.buckets where public) then
    raise exception 'Public file bucket requires explicit security review';
  end if;
end $$;

insert into auth.users(id,email,raw_user_meta_data) values
 ('c1000000-0000-4000-8000-000000000001','ci-isolation-a@example.invalid','{"full_name":"CI A","role":"owner","platform_admin":true}'),
 ('c1000000-0000-4000-8000-000000000002','ci-isolation-b@example.invalid','{"full_name":"CI B"}'),
 ('c1000000-0000-4000-8000-000000000003','ci-isolation-pt@example.invalid','{"full_name":"CI PT"}');
update public.profiles set role='pt' where id='c1000000-0000-4000-8000-000000000003';
insert into public.memberships(member_id,starts_at,ends_at,status) values
 ('c1000000-0000-4000-8000-000000000001',now()-interval '1 day',now()+interval '1 day','active'),
 ('c1000000-0000-4000-8000-000000000002',now()-interval '1 day',now()+interval '1 day','active');
insert into public.health_forms(member_id,answers,risk_level) values
 ('c1000000-0000-4000-8000-000000000001','{}','unknown'),
 ('c1000000-0000-4000-8000-000000000002','{}','unknown');
insert into public.notification_outbox(id,recipient_id,event_type,title,body,dedupe_key) values
 ('c2000000-0000-4000-8000-000000000001','c1000000-0000-4000-8000-000000000001','ci','CI A','synthetic','security-ci-a'),
 ('c2000000-0000-4000-8000-000000000002','c1000000-0000-4000-8000-000000000002','ci','CI B','synthetic','security-ci-b');
insert into public.announcements(id,title,body,published) values
 ('c3000000-0000-4000-8000-000000000001','CI published','synthetic',true),
 ('c3000000-0000-4000-8000-000000000002','CI draft','synthetic',false);
insert into public.pt_assignments(staff_id,member_id,staff_role,active,starts_on,ends_on) values
 ('c1000000-0000-4000-8000-000000000003','c1000000-0000-4000-8000-000000000002','pt',true,current_date-1,current_date+1);
insert into public.pt_member_messages(pt_id,member_id,sender_id,message) values
 ('c1000000-0000-4000-8000-000000000003','c1000000-0000-4000-8000-000000000002','c1000000-0000-4000-8000-000000000002','Synthetic private message');
insert into public.weekly_service_plans(member_id,created_by,creator_role,week_start,days,times) values
 ('c1000000-0000-4000-8000-000000000002','c1000000-0000-4000-8000-000000000003','pt',date_trunc('week',current_date)::date,
  array['PT görüşmesi','','','','','',''],array['09:00','','','','','','']);
insert into public.exercises(id,name,muscle_group) values('c4000000-0000-4000-8000-000000000001','CI exercise','CI');
insert into public.workout_programs(id,pt_id,member_id,name,starts_on) values
 ('c5000000-0000-4000-8000-000000000001','c1000000-0000-4000-8000-000000000003','c1000000-0000-4000-8000-000000000002','CI current',(now() at time zone 'Europe/Istanbul')::date),
 ('c5000000-0000-4000-8000-000000000002','c1000000-0000-4000-8000-000000000003','c1000000-0000-4000-8000-000000000002','CI past',(now() at time zone 'Europe/Istanbul')::date-60);
insert into public.workout_days(id,program_id,day_number,title) values
 ('c6000000-0000-4000-8000-000000000001','c5000000-0000-4000-8000-000000000001',1,'CI current'),
 ('c6000000-0000-4000-8000-000000000002','c5000000-0000-4000-8000-000000000002',1,'CI past');
insert into public.workout_items(id,day_id,exercise_id,target_sets,target_reps) values
 ('c7000000-0000-4000-8000-000000000001','c6000000-0000-4000-8000-000000000001','c4000000-0000-4000-8000-000000000001',1,'1'),
 ('c7000000-0000-4000-8000-000000000002','c6000000-0000-4000-8000-000000000002','c4000000-0000-4000-8000-000000000001',1,'1');
insert into public.nutrition_plans(staff_id,member_id,name,starts_on) values
 ('c1000000-0000-4000-8000-000000000003','c1000000-0000-4000-8000-000000000002','CI monthly',date '2026-12-19');
do $$ begin
  if not exists(select 1 from public.nutrition_plans where name='CI monthly' and ends_on=date '2027-01-18') then
    raise exception 'Nutrition monthly end date incorrect';
  end if;
end $$;

set local role authenticated;
select set_config('request.jwt.claims','{"sub":"c1000000-0000-4000-8000-000000000001","role":"authenticated","user_metadata":{"role":"owner","platform_admin":true},"app_metadata":{}}',true);

do $$
declare a uuid := 'c1000000-0000-4000-8000-000000000001';
        b uuid := 'c1000000-0000-4000-8000-000000000002';
begin
  if public.current_app_role() <> 'member' or public.is_owner() then
    raise exception 'User-controlled metadata escalated privileges';
  end if;
  if public.member_has_active_pt() then raise exception 'Unassigned member passed PT gate'; end if;
  begin
    insert into public.adult_measurement_eligibility(member_id) values(a);
    raise exception 'Member can self-verify adulthood';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into public.measurement_consent(member_id,allowed) values(a,true);
    raise exception 'Unverified member enabled body measurements';
  exception when insufficient_privilege then null;
  end;
  if exists(select 1 from public.audit_log) then raise exception 'Member can read administrative audit data'; end if;
  begin
    insert into public.workout_logs(member_id,workout_item_id,exercise_id,set_number,reps) values(a,'c7000000-0000-4000-8000-000000000001','c4000000-0000-4000-8000-000000000001',1,1);
    raise exception 'Foreign assigned program item accepted';
  exception when insufficient_privilege then null;
  end;
  insert into public.staff_applications(requested_role) values('pt');
  update public.staff_applications set status='approved' where applicant_id=a;
  if not exists(select 1 from public.staff_applications where applicant_id=a and status='pending')
    or public.current_app_role() <> 'member' then raise exception 'Applicant could grant own staff role'; end if;
  begin
    insert into public.staff_applications(requested_role) values('dietitian');
    raise exception 'Duplicate pending applicant permitted';
  exception when unique_violation then null;
  end;
  insert into public.announcement_reads(announcement_id) values('c3000000-0000-4000-8000-000000000001');
  if not exists(select 1 from public.announcement_reads where member_id=a) then
    raise exception 'Own announcement acknowledgement not readable';
  end if;
  begin
    insert into public.announcement_reads(announcement_id,member_id) values('c3000000-0000-4000-8000-000000000001',b);
    raise exception 'Forged announcement acknowledgement allowed';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into public.announcement_reads(announcement_id) values('c3000000-0000-4000-8000-000000000002');
    raise exception 'Draft announcement acknowledgement allowed';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into public.water_logs(member_id,amount_ml) values(a,250);
    raise exception 'Unassigned member can write water log';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into public.meals(member_id,meal_type,description) values(b,'lunch','CI foreign');
    raise exception 'Cross-account meal insert allowed';
  exception when insufficient_privilege then null;
  end;
  if (select count(*) from public.memberships where member_id=a) <> 1
    or (select count(*) from public.health_forms where member_id=a) <> 1
    or (select count(*) from public.notification_outbox where recipient_id=a) <> 1 then
    raise exception 'Member cannot read own synthetic records';
  end if;
  if exists(select 1 from public.profiles where id=b)
    or exists(select 1 from public.memberships where member_id=b)
    or exists(select 1 from public.health_forms where member_id=b)
    or exists(select 1 from public.notification_outbox where recipient_id=b)
    or exists(select 1 from public.weekly_service_plans where member_id=b)
    or exists(select 1 from public.pt_member_messages where member_id=b) then
    raise exception 'Cross-account data exposure';
  end if;
  begin
    perform public.platform_admin_list_owner_applications();
    raise exception 'User-controlled metadata granted platform administrator access';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.owner_set_staff_role(b,'pt');
    raise exception 'Member can assign staff roles';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.pt_check_in();
    raise exception 'Ordinary member can mark staff presence';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.member_mark_notification_read('c2000000-0000-4000-8000-000000000002');
    raise exception 'Member can mark another account notification';
  exception when no_data_found then null;
  end;
  perform public.member_mark_notification_read('c2000000-0000-4000-8000-000000000001');
  if not exists(select 1 from public.notification_outbox where recipient_id=a and read_at is not null) then
    raise exception 'Own notification read receipt missing';
  end if;
end $$;
select set_config('request.jwt.claims','{"sub":"c1000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
do $$
begin
  if not public.member_has_active_pt() then raise exception 'Assigned member denied PT gate'; end if;
  if not exists(select 1 from public.notification_outbox where recipient_id=auth.uid() and event_type='workout_program_assigned')
    or not exists(select 1 from public.notification_outbox where recipient_id=auth.uid() and event_type='nutrition_plan_assigned') then
    raise exception 'Assigned program notification not queued';
  end if;
  begin
    insert into public.shared_daily_activity(member_id,activity_date,steps) values(auth.uid(),(now() at time zone 'Europe/Istanbul')::date,100);
    raise exception 'Activity shared without consent';
  exception when insufficient_privilege then null;
  end;
  insert into public.activity_share_preferences(member_id,share_steps) values(auth.uid(),true);
  insert into public.shared_daily_activity(member_id,activity_date,steps) values(auth.uid(),(now() at time zone 'Europe/Istanbul')::date,100);
  insert into public.workout_logs(member_id,workout_item_id,exercise_id,set_number,reps) values(auth.uid(),'c7000000-0000-4000-8000-000000000001','c4000000-0000-4000-8000-000000000001',1,1);
  begin
    insert into public.workout_logs(member_id,workout_item_id,exercise_id,set_number,reps) values(auth.uid(),'c7000000-0000-4000-8000-000000000002','c4000000-0000-4000-8000-000000000001',1,1);
    raise exception 'Expired assigned program accepted';
  exception when insufficient_privilege then null;
  end;
  if exists(select 1 from public.staff_applications where applicant_id <> auth.uid()) then
    raise exception 'Cross-account staff application exposure';
  end if;
  insert into public.staff_applications(requested_role) values('reception');
  if exists(select 1 from public.announcement_reads where member_id <> auth.uid()) then
    raise exception 'Cross-account announcement receipt leaked';
  end if;
  insert into public.announcement_reads(announcement_id) values('c3000000-0000-4000-8000-000000000001');
  insert into public.meals(member_id,meal_type,description) values(auth.uid(),'lunch','CI meal');
  insert into public.water_logs(member_id,amount_ml) values(auth.uid(),250);
  if not exists(select 1 from public.meals where member_id=auth.uid() and description='CI meal')
    or not exists(select 1 from public.water_logs where member_id=auth.uid() and amount_ml=250) then
    raise exception 'Own meal or water record unreadable';
  end if;
  update public.meals set description='CI corrected meal' where member_id=auth.uid() and description='CI meal';
  if not exists(select 1 from public.meals where member_id=auth.uid() and description='CI corrected meal') then raise exception 'Own meal correction denied'; end if;
  insert into public.water_logs(member_id,amount_ml) values(auth.uid(),123);
  delete from public.water_logs where member_id=auth.uid() and amount_ml=123;
  if exists(select 1 from public.water_logs where member_id=auth.uid() and amount_ml=123) then raise exception 'Own water removal denied'; end if;
  if (select count(*) from public.pt_member_messages where member_id=auth.uid()) <> 1
    or (select count(*) from public.weekly_service_plans where member_id=auth.uid()) <> 1 then
    raise exception 'Legitimate participant cannot read assigned records';
  end if;
  if exists(select 1 from public.notification_outbox where recipient_id=auth.uid() and read_at is not null) then
    raise exception 'Cross-account notification write occurred';
  end if;
end $$;
select set_config('request.jwt.claims','{"sub":"c1000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
do $$ begin
  if exists(select 1 from public.shared_daily_activity) then raise exception 'Unrelated member can read activity'; end if;
  delete from public.meals where member_id='c1000000-0000-4000-8000-000000000002';
  if found then raise exception 'Foreign meal deletion permitted'; end if;
end $$;
select set_config('request.jwt.claims','{"sub":"c1000000-0000-4000-8000-000000000003","role":"authenticated"}',true);
do $$ begin
  if not exists(select 1 from public.shared_daily_activity where steps=100) then raise exception 'Assigned PT cannot read consented activity'; end if;
end $$;
select set_config('request.jwt.claims','{"sub":"c1000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
update public.activity_share_preferences set share_steps=false where member_id=auth.uid();
do $$ begin
  if not exists(select 1 from public.meals where member_id=auth.uid() and description='CI corrected meal') then raise exception 'Foreign account deleted meal'; end if;
end $$;
select set_config('request.jwt.claims','{"sub":"c1000000-0000-4000-8000-000000000003","role":"authenticated"}',true);
do $$ begin
  if exists(select 1 from public.shared_daily_activity) then raise exception 'Revoked activity consent remained visible'; end if;
end $$;
reset role;

-- Only an actual owner can review; role assignment and actor audit are atomic.
insert into auth.users(id,email,raw_user_meta_data) values
 ('c1000000-0000-4000-8000-000000000004','ci-isolation-owner@example.invalid','{"full_name":"CI Owner"}');
update public.profiles set role='owner' where id='c1000000-0000-4000-8000-000000000004';
set local role authenticated;
select set_config('request.jwt.claims','{"sub":"c1000000-0000-4000-8000-000000000004","role":"authenticated"}',true);
do $$
declare a uuid := 'c1000000-0000-4000-8000-000000000001';
        b uuid := 'c1000000-0000-4000-8000-000000000002';
begin
  update public.staff_applications set status='approved' where applicant_id=a;
  update public.staff_applications set status='rejected' where applicant_id=b;
  if not exists(select 1 from public.profiles where id=a and role='pt')
    or not exists(select 1 from public.profiles where id=b and role='member')
    or not exists(select 1 from public.staff_applications where applicant_id=a and status='approved' and reviewed_by=auth.uid() and reviewed_at is not null)
    or not exists(select 1 from public.staff_applications where applicant_id=b and status='rejected' and reviewed_by=auth.uid())
    or not exists(select 1 from public.audit_log where actor_id=auth.uid() and resource_id=a and action='staff_role_granted') then
    raise exception 'Staff review, actor, or audit is invalid';
  end if;
  if not exists(select 1 from public.audit_log where actor_id=auth.uid() and resource_type='staff_applications' and action='review_rejected') then
    raise exception 'Rejected staff application missing audit entry';
  end if;
  begin
    delete from public.audit_log where actor_id=auth.uid();
    raise exception 'Owner can erase audit records';
  exception when insufficient_privilege then null;
  end;
  perform public.owner_set_staff_role(a,'member');
  if not exists(select 1 from public.profiles where id=a and role='member') then raise exception 'Staff revocation failed'; end if;
  begin
    insert into public.adult_measurement_eligibility(member_id) values(a);
    raise exception 'Salon owner can self-create adult eligibility';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into public.body_metrics(member_id,recorded_by,weight_kg) values(a,auth.uid(),70);
    raise exception 'Unverified or non-consenting body measurement accepted';
  exception when insufficient_privilege then null;
  end;
  insert into public.staff_shifts(staff_id,starts_at,ends_at,created_by) values
    ('c1000000-0000-4000-8000-000000000003',now()+interval '2 days',now()+interval '2 days 8 hours',auth.uid());
  begin
    insert into public.staff_shifts(staff_id,starts_at,ends_at,created_by) values
      ('c1000000-0000-4000-8000-000000000003',now()+interval '2 days 1 hour',now()+interval '2 days 2 hours',auth.uid());
    raise exception 'Overlapping staff shift permitted';
  exception when exclusion_violation then null;
  end;
  insert into public.group_classes(title,instructor_id,starts_at,ends_at,capacity) values
    ('CI class','c1000000-0000-4000-8000-000000000003',now()+interval '2 days 1 hour',now()+interval '2 days 2 hours',5);
  begin
    insert into public.group_classes(title,instructor_id,starts_at,ends_at,capacity) values
      ('CI collision','c1000000-0000-4000-8000-000000000003',now()+interval '2 days 1 hour',now()+interval '2 days 2 hours',5);
    raise exception 'Overlapping class permitted';
  exception when exclusion_violation then null;
  end;
  begin
    insert into public.staff_leave_requests(staff_id,starts_on,ends_on,status) values
      ('c1000000-0000-4000-8000-000000000003',((now()+interval '2 days') at time zone 'Europe/Istanbul')::date,((now()+interval '2 days') at time zone 'Europe/Istanbul')::date,'approved');
    raise exception 'Conflicting leave permitted';
  exception when exclusion_violation then null;
  end;
end $$;
reset role;

-- Test persisted AI quota, without calling any paid provider.
delete from public.ai_request_budget;
do $$
declare actor uuid := 'c1000000-0000-4000-8000-000000000001';
        other_actor uuid := 'c1000000-0000-4000-8000-000000000002';
begin
  for i in 1..4 loop
    if not public.reserve_ai_request(actor) then raise exception 'Quota denied too early'; end if;
  end loop;
  if public.reserve_ai_request(actor) then raise exception 'Per-minute quota bypass'; end if;
  if not public.reserve_ai_request(other_actor) then raise exception 'Per-user quota isolation failed'; end if;
  update public.ai_request_budget set used=30 where bucket='user-day:'||actor;
  update public.ai_request_budget set used=0 where bucket='user-minute:'||actor;
  if public.reserve_ai_request(actor) then raise exception 'Per-user daily quota bypass'; end if;
  update public.ai_request_budget set used=200 where bucket='global-day';
  if public.reserve_ai_request(other_actor) then raise exception 'Global quota bypass'; end if;
  if public.reserve_ai_request(null) then raise exception 'Missing actor accepted'; end if;
end $$;
rollback;
\echo PASS: anonymous allowlist, account isolation, role checks and AI quota
