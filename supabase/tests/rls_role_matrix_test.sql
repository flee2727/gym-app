-- Disposable database only: all test records are rolled back.
-- Role-switched RLS matrix for health, nutrition, messaging and notifications.
-- Each assertion runs as the real PostgREST role with a JWT subject claim.
begin;

insert into auth.users(id,email,raw_user_meta_data) values
 ('00000000-0000-4000-8400-000000000001','rls-owner@example.invalid','{}'),
 ('00000000-0000-4000-8400-000000000002','rls-member-a@example.invalid','{}'),
 ('00000000-0000-4000-8400-000000000003','rls-member-b@example.invalid','{}'),
 ('00000000-0000-4000-8400-000000000004','rls-pt-assigned@example.invalid','{}'),
 ('00000000-0000-4000-8400-000000000005','rls-pt-unassigned@example.invalid','{}'),
 ('00000000-0000-4000-8400-000000000006','rls-dietitian@example.invalid','{}'),
 ('00000000-0000-4000-8400-000000000007','rls-reception@example.invalid','{}');

update public.profiles set role='owner' where id='00000000-0000-4000-8400-000000000001';
update public.profiles set role='pt' where id='00000000-0000-4000-8400-000000000004';
update public.profiles set role='pt' where id='00000000-0000-4000-8400-000000000005';
update public.profiles set role='dietitian' where id='00000000-0000-4000-8400-000000000006';
update public.profiles set role='reception' where id='00000000-0000-4000-8400-000000000007';
update public.profiles set birth_date=(current_date-interval '28 years')::date
  where id in ('00000000-0000-4000-8400-000000000002','00000000-0000-4000-8400-000000000003');

insert into public.age_verification(user_id,verified_birth_date,verified_by)
select id,(current_date-interval '28 years')::date,'00000000-0000-4000-8400-000000000001'
from public.profiles
where id in ('00000000-0000-4000-8400-000000000002','00000000-0000-4000-8400-000000000003');

insert into public.pt_assignments(staff_id,member_id,staff_role,active) values
 ('00000000-0000-4000-8400-000000000004','00000000-0000-4000-8400-000000000002','pt',true),
 ('00000000-0000-4000-8400-000000000006','00000000-0000-4000-8400-000000000002','dietitian',true);

insert into public.memberships(member_id,starts_at,ends_at,status) values
 ('00000000-0000-4000-8400-000000000002',now()-interval '1 day',now()+interval '30 days','active'),
 ('00000000-0000-4000-8400-000000000003',now()-interval '1 day',now()+interval '30 days','active');

insert into public.consents(member_id,consent_kind,version,accepted,accepted_at) values
 ('00000000-0000-4000-8400-000000000002','health_data','v1.1',true,now());

insert into public.health_forms(member_id,answers) values
 ('00000000-0000-4000-8400-000000000002','{"sport_history":"yes","health_data_shared":true}'),
 ('00000000-0000-4000-8400-000000000003','{"sport_history":"no","health_data_shared":true}');

insert into public.meals(member_id,meal_type,description) values
 ('00000000-0000-4000-8400-000000000002','lunch','A lunch'),
 ('00000000-0000-4000-8400-000000000003','lunch','B lunch');

insert into public.measurement_consent(member_id,allowed)
values ('00000000-0000-4000-8400-000000000002',true);

insert into public.body_metrics(member_id,recorded_by,weight_kg) values
 ('00000000-0000-4000-8400-000000000002','00000000-0000-4000-8400-000000000004',72.5);

insert into public.exercises(id,name,muscle_group)
values ('00000000-0000-4000-8400-0000000000e1','Squat','legs')
on conflict (id) do nothing;

insert into public.workout_logs(member_id,exercise_id,set_number,reps,weight)
values ('00000000-0000-4000-8400-000000000002','00000000-0000-4000-8400-0000000000e1',1,8,80);

insert into public.workout_programs(pt_id,member_id,name,active,starts_on) values
 ('00000000-0000-4000-8400-000000000004','00000000-0000-4000-8400-000000000002','PT plan',true,current_date-1);

insert into public.pt_member_messages(pt_id,member_id,sender_id,message) values
 ('00000000-0000-4000-8400-000000000004','00000000-0000-4000-8400-000000000002','00000000-0000-4000-8400-000000000004','A private message');

insert into public.notification_outbox(recipient_id,event_type,title,body,dedupe_key) values
 ('00000000-0000-4000-8400-000000000002','test','A','A','rls-a'),
 ('00000000-0000-4000-8400-000000000003','test','B','B','rls-b');

insert into public.ai_transfer_permissions(user_id,notice_version,accepted)
values ('00000000-0000-4000-8400-000000000002','v1',true);

do $$
declare
  owner_id uuid := '00000000-0000-4000-8400-000000000001';
  member_a uuid := '00000000-0000-4000-8400-000000000002';
  member_b uuid := '00000000-0000-4000-8400-000000000003';
  pt_assigned uuid := '00000000-0000-4000-8400-000000000004';
  pt_unassigned uuid := '00000000-0000-4000-8400-000000000005';
  dietitian_id uuid := '00000000-0000-4000-8400-000000000006';
  reception_id uuid := '00000000-0000-4000-8400-000000000007';
  n integer;
  seen integer;
begin
  -- Anonymous clients have no access to application tables or onboarding RPC.
  perform set_config('request.jwt.claim.sub','',true);
  perform set_config('request.jwt.claim.role','anon',true);
  perform set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);
  set local role anon;
  -- Supabase grants table access to anon by default, so assert RLS returns no
  -- rows instead of expecting a missing table privilege.
  begin
    select count(*) into n from public.health_forms;
    if n <> 0 then raise exception 'anonymous read health_forms'; end if;
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.complete_member_onboarding('{}'::jsonb,true,'v1','v1','X');
    raise exception 'anonymous onboarding RPC executed';
  exception when insufficient_privilege then null;
  end;
  select count(*) into n from public.exercises;
  if n < 1 then
    raise exception 'anonymous exercise catalogue read failed';
  end if;
  reset role;

  -- Member A sees only own rows.
  perform set_config('request.jwt.claim.sub',member_a::text,true);
  perform set_config('request.jwt.claims', json_build_object('sub', member_a::text, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.role','authenticated',true);
  set local role authenticated;
  select count(*) into n from public.health_forms;
  if n <> 1 then raise exception 'member A health_forms=% (expected 1)', n; end if;
  select count(*) into n from public.meals;
  if n <> 1 then raise exception 'member A meals=% (expected 1)', n; end if;
  select count(*) into n from public.body_metrics;
  if n <> 1 then raise exception 'member A body_metrics=% (expected 1)', n; end if;
  select count(*) into n from public.pt_member_messages;
  if n <> 1 then raise exception 'member A messages=% (expected 1)', n; end if;
  select count(*) into n from public.notification_outbox;
  if n <> 1 then raise exception 'member A notifications=% (expected 1)', n; end if;
  select count(*) into n from public.ai_transfer_permissions;
  if n <> 1 then raise exception 'member A AI consent=% (expected 1)', n; end if;
  begin
    select birth_date from public.profiles;
    raise exception 'birth_date column readable by member';
  exception when insufficient_privilege then null;
  end;
  begin
    update public.profiles set role='owner' where id=member_a;
    raise exception 'member updated own role';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into public.consents(member_id,consent_kind,version,accepted)
    values (member_a,'health_data','v1.1',true);
    raise exception 'member inserted consent directly';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into public.health_forms(member_id,answers) values (member_a,'{}');
    raise exception 'member inserted health form directly';
  exception when insufficient_privilege then null;
  end;
  reset role;

  -- Member B cannot see member A data.
  perform set_config('request.jwt.claim.sub',member_b::text,true);
  perform set_config('request.jwt.claims', json_build_object('sub', member_b::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  select count(*) into n from public.health_forms;
  if n <> 1 then raise exception 'member B health_forms=% (expected own 1)', n; end if;
  if exists (select 1 from public.health_forms where member_id = member_a) then
    raise exception 'member B read member A health form';
  end if;
  select count(*) into n from public.body_metrics;
  if n <> 0 then raise exception 'member B read body_metrics'; end if;
  select count(*) into n from public.pt_member_messages;
  if n <> 0 then raise exception 'member B read private messages'; end if;
  if exists (select 1 from public.meals where member_id = member_a) then
    raise exception 'member B read member A meals';
  end if;
  reset role;

  -- Assigned PT reads only assigned member data while consent is current.
  perform set_config('request.jwt.claim.sub',pt_assigned::text,true);
  perform set_config('request.jwt.claims', json_build_object('sub', pt_assigned::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  select count(*) into n from public.health_forms;
  if n <> 1 then raise exception 'assigned PT health_forms=% (expected 1)', n; end if;
  select count(*) into n from public.meals;
  if n <> 1 then raise exception 'assigned PT meals=% (expected 1)', n; end if;
  select count(*) into n from public.body_metrics;
  if n <> 1 then raise exception 'assigned PT body_metrics=% (expected 1)', n; end if;
  select count(*) into n from public.workout_logs;
  if n <> 1 then raise exception 'assigned PT workout_logs=% (expected 1)', n; end if;
  select count(*) into n from public.notification_outbox;
  if n <> 0 then raise exception 'assigned PT read notifications'; end if;
  reset role;

  -- Unassigned PT sees nothing private.
  perform set_config('request.jwt.claim.sub',pt_unassigned::text,true);
  perform set_config('request.jwt.claims', json_build_object('sub', pt_unassigned::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  select count(*) into n from public.health_forms;
  if n <> 0 then raise exception 'unassigned PT health_forms=%', n; end if;
  select count(*) into n from public.meals;
  if n <> 0 then raise exception 'unassigned PT meals=%', n; end if;
  select count(*) into n from public.body_metrics;
  if n <> 0 then raise exception 'unassigned PT body_metrics=%', n; end if;
  select count(*) into n from public.workout_logs;
  if n <> 0 then raise exception 'unassigned PT workout_logs=%', n; end if;
  select count(*) into n from public.pt_member_messages;
  if n <> 0 then raise exception 'unassigned PT messages=%', n; end if;
  reset role;

  -- Assigned dietitian has the documented nutrition scope only.
  perform set_config('request.jwt.claim.sub',dietitian_id::text,true);
  perform set_config('request.jwt.claims', json_build_object('sub', dietitian_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  select count(*) into n from public.health_forms;
  if n <> 1 then raise exception 'dietitian health_forms=% (expected 1)', n; end if;
  select count(*) into n from public.meals;
  if n <> 1 then raise exception 'dietitian meals=% (expected 1)', n; end if;
  select count(*) into n from public.pt_member_messages;
  if n <> 0 then raise exception 'dietitian read private messages'; end if;
  reset role;

  -- Reception reads the directory and check-ins but no health form.
  perform set_config('request.jwt.claim.sub',reception_id::text,true);
  perform set_config('request.jwt.claims', json_build_object('sub', reception_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  select count(*) into n from public.health_forms;
  if n <> 0 then raise exception 'reception health_forms=%', n; end if;
  select count(*) into n from public.notification_outbox;
  if n <> 0 then raise exception 'reception notifications=%', n; end if;
  if not exists (select 1 from public.profiles where id = member_a) then
    raise exception 'reception cannot read member directory';
  end if;
  reset role;

  -- Owner has no direct health form or private message access.
  perform set_config('request.jwt.claim.sub',owner_id::text,true);
  perform set_config('request.jwt.claims', json_build_object('sub', owner_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  select count(*) into n from public.health_forms;
  if n <> 0 then raise exception 'owner direct health_forms=% (expected 0)', n; end if;
  select count(*) into n from public.pt_member_messages;
  if n <> 0 then raise exception 'owner read private messages'; end if;
  select count(*) into n from public.notification_outbox;
  if n <> 2 then raise exception 'owner notifications=% (expected 2)', n; end if;
  select count(*) into n from public.owner_get_health_form(member_a);
  if n <> 1 then raise exception 'audited owner health RPC=% (expected 1)', n; end if;
  select count(*) into seen from public.audit_log
   where action='read' and resource_type='health_forms' and actor_id=owner_id;
  if seen < 1 then raise exception 'owner health read was not audited'; end if;
  reset role;

  -- Withdrawn health consent closes staff and owner access immediately.
  insert into public.consents(member_id,consent_kind,version,accepted,accepted_at)
  values (member_a,'health_data','v1.1',false,now());

  perform set_config('request.jwt.claim.sub',pt_assigned::text,true);
  perform set_config('request.jwt.claims', json_build_object('sub', pt_assigned::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  select count(*) into n from public.health_forms;
  if n <> 0 then raise exception 'PT kept health access after withdrawal'; end if;
  select count(*) into n from public.meals;
  if n <> 0 then raise exception 'PT kept meal access after withdrawal'; end if;
  select count(*) into n from public.body_metrics;
  if n <> 0 then raise exception 'PT kept body metric access after withdrawal'; end if;
  reset role;

  perform set_config('request.jwt.claim.sub',owner_id::text,true);
  perform set_config('request.jwt.claims', json_build_object('sub', owner_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  select count(*) into n from public.owner_get_health_form(member_a);
  if n <> 0 then raise exception 'owner health RPC ignored withdrawal'; end if;
  reset role;
end $$;

rollback;
