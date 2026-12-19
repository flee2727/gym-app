begin;
CREATE OR REPLACE FUNCTION public.complete_member_onboarding(p_health_answers jsonb, p_health_consent boolean, p_kvkk_version text, p_contract_version text, p_signed_name text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_member_id uuid := (select auth.uid());
  current_notice_version text;
  current_contract_version text;
  current_contract_text text;
  safe_answers jsonb;
  field_name text;
begin
  if v_member_id is null or public.current_app_role() is distinct from 'member'::public.app_role then
    raise exception 'Member role required' using errcode='42501';
  end if;
  perform 1 from public.profiles where id=v_member_id for update;
  if octet_length(coalesce(p_health_answers::text,''))>16384 or length(coalesce(p_signed_name,''))>200 then raise exception 'Input too large' using errcode='22023'; end if;
  if p_health_consent is null then raise exception 'Health consent choice is required'; end if;
  if length(trim(coalesce(p_signed_name,'')))<3 then raise exception 'A valid member name is required'; end if;
  if jsonb_typeof(coalesce(p_health_answers,'{}'::jsonb))<>'object' then
    raise exception 'Health answers must be an object';
  end if;

  select gs.kvkk_notice_version,gs.membership_contract_version,gs.membership_contract_text
    into current_notice_version,current_contract_version,current_contract_text
  from public.gym_settings gs
  where gs.kvkk_notice is not null
    and length(trim(gs.kvkk_notice))>=100
    and gs.membership_contract_text is not null
    and length(trim(gs.membership_contract_text))>=200
  order by gs.created_at limit 1;

  if current_notice_version is null or p_kvkk_version is distinct from current_notice_version then
    raise exception 'Current business KVKK notice must be acknowledged';
  end if;
  if current_contract_version is null or p_contract_version is distinct from current_contract_version then
    raise exception 'Current membership contract must be accepted';
  end if;

  safe_answers:=jsonb_build_object(
    'sport_history',p_health_answers->'sport_history',
    'health_data_shared',p_health_consent,
    'intake_version',2
  );
  if p_health_consent then
    foreach field_name in array array[
      'heart_condition','blood_pressure','diabetes','asthma','joint_back_issue',
      'regular_medication','other_condition','none','prefer_not_to_say','other_condition_note'
    ] loop
      if p_health_answers ? field_name then
        safe_answers:=safe_answers||jsonb_build_object(field_name,p_health_answers->field_name);
      end if;
    end loop;
  end if;

  insert into public.health_forms(member_id,answers,risk_level,submitted_at)
  values(v_member_id,safe_answers,'unknown',now())
  on conflict(member_id) do update
    set answers=excluded.answers,risk_level='unknown',submitted_at=excluded.submitted_at;

  insert into public.consents(member_id,consent_kind,version,accepted,accepted_at)
  values
    (v_member_id,'kvkk'::public.consent_type,current_notice_version,true,now()),
    (v_member_id,'health_data'::public.consent_type,'v1.1',p_health_consent,
      case when p_health_consent then now() else null end);

  insert into public.contracts(member_id,contract_version,contract_text_hash,signature_data,signed_at)
  values(
    v_member_id,
    current_contract_version,
    encode(extensions.digest(convert_to(current_contract_text,'UTF8'),'sha256'),'hex'),
    trim(p_signed_name),
    now()
  );
end;
$function$;
CREATE OR REPLACE FUNCTION public.withdraw_health_consent()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ declare u uuid:=auth.uid(); begin
if u is null or public.current_app_role() is distinct from 'member'::public.app_role then raise exception 'Member role required' using errcode='42501'; end if;
perform 1 from public.profiles where id=auth.uid() for update;
insert into public.consents(member_id,consent_kind,version,accepted,accepted_at) values(u,'health_data','v1.1',false,null);
update public.health_forms set answers=jsonb_build_object('sport_history',answers->'sport_history','health_data_shared',false,'intake_version',2),risk_level='unknown' where member_id=u;
insert into public.audit_log(actor_id,action,resource_type,resource_id) values(u,'withdraw_consent','health_forms',u);
end $function$;
CREATE OR REPLACE FUNCTION public.create_individual_nutrition_plan(target_member uuid, plan_name text, plan_notes text, plan_items jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  new_plan_id uuid;
  next_version integer;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if public.current_app_role() is distinct from 'dietitian'::public.app_role then
    raise exception 'Dietitian role required' using errcode = '42501';
  end if;
  if not coalesce(public.has_active_assignment(target_member,array['dietitian'::public.app_role]),false) or not coalesce(public.has_current_health_consent(target_member),false) then
    raise exception 'Active dietitian assignment and current consent required' using errcode='42501';
  end if;
  perform 1 from public.profiles where id=target_member for update;
  if not exists(select 1 from public.age_verification av join public.profiles p on p.id=av.user_id and p.birth_date=av.verified_birth_date where av.user_id=target_member and av.revoked_at is null and av.verified_by is not null and av.verified_birth_date<=(current_date-interval '18 years')::date) then raise exception 'Verified adult eligibility required' using errcode='42501'; end if;
  if not coalesce(public.has_active_assignment(target_member,array['dietitian'::public.app_role]),false) or not coalesce(public.has_current_health_consent(target_member),false) then
    raise exception 'Active dietitian assignment and current consent required' using errcode='42501';
  end if;
  if not exists (
    select 1 from public.profiles p
    where p.id = target_member and p.role = 'member'::public.app_role
  ) then
    raise exception 'Target member account required' using errcode = '42501';
  end if;
  if nullif(trim(plan_name), '') is null or plan_items is null
    or jsonb_typeof(plan_items) is distinct from 'array'
    or jsonb_array_length(plan_items) = 0
    or jsonb_array_length(plan_items) > 40 then
    raise exception 'Plan name and one to forty meal items are required';
  end if;

  select coalesce(max(p.version_number), 0) + 1 into next_version
  from public.nutrition_plans p where p.member_id = target_member;

  update public.nutrition_plans
    set active = false, replaced_at = now()
    where member_id = target_member and active = true;

  insert into public.nutrition_plans(staff_id, member_id, name, notes, active, version_number)
    values ((select auth.uid()), target_member, trim(plan_name), nullif(trim(plan_notes), ''), true, next_version)
    returning id into new_plan_id;

  insert into public.nutrition_plan_items(
    plan_id, meal_type, title, description, calories, protein_g, carbs_g, fat_g, sort_order
  )
  select new_plan_id,
    item->>'meal_type',
    item->>'title',
    item->>'description',
    nullif(item->>'calories', '')::numeric,
    nullif(item->>'protein_g', '')::numeric,
    nullif(item->>'carbs_g', '')::numeric,
    nullif(item->>'fat_g', '')::numeric,
    coalesce((item->>'sort_order')::integer, 0)
  from jsonb_array_elements(plan_items) item;

  return new_plan_id;
end;
$function$;
CREATE OR REPLACE FUNCTION public.create_individual_workout_program(target_member uuid, program_name text, program_start date, program_days jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  new_program_id uuid;
  target_role public.app_role;
  day_item jsonb;
  exercise_item jsonb;
  new_day_id uuid;
  day_index integer := 0;
  item_index integer;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;

  if not coalesce(public.current_app_role() in ('pt'::public.app_role, 'owner'::public.app_role), false) then
    raise exception 'PT or owner role required' using errcode = '42501';
  end if;

  if not public.is_owner() and not public.has_active_assignment(target_member, array['pt']::public.app_role[]) then
    raise exception 'Active PT assignment required' using errcode = '42501';
  end if;

  if length(coalesce(program_name,''))>150 or octet_length(coalesce(program_days::text,''))>65536 then raise exception 'Input too large' using errcode='22023'; end if;
  perform 1 from public.profiles where id=target_member for update;
  if not public.is_owner() and not public.has_active_assignment(target_member,array['pt']::public.app_role[]) then raise exception 'Active PT assignment required' using errcode='42501'; end if;
  select role into target_role
    from public.profiles
   where id = target_member;
  if target_role is distinct from 'member'::public.app_role then
    raise exception 'Target member account required' using errcode = '42501';
  end if;

  if nullif(trim(program_name), '') is null
     or program_days is null
     or jsonb_typeof(program_days) is distinct from 'array'
     or jsonb_array_length(program_days) < 1
     or jsonb_array_length(program_days) > 7 then
    raise exception 'Program name and one to seven days are required';
  end if;

  if exists (
    select 1 from jsonb_array_elements(program_days) d
    where jsonb_typeof(d) is distinct from 'object'
       or nullif(trim(d->>'title'), '') is null
       or jsonb_typeof(d->'items') is distinct from 'array'
       or jsonb_array_length(d->'items') < 1
       or jsonb_array_length(d->'items') > 30
       or length(d->>'title')>150
  ) then
    raise exception 'Every training day needs a title and at least one exercise';
  end if;

  if exists (
    select 1
    from jsonb_array_elements(program_days) d,
         jsonb_array_elements(d->'items') i
    where nullif(i->>'exercise_id', '') is null
       or nullif(i->>'target_reps', '') is null
       or length(i->>'target_reps')>40
       or length(coalesce(i->>'notes',''))>1000
       or length(coalesce(i->>'program_note',''))>1000
       or coalesce(nullif(i->>'target_weight','')::numeric,0)<0
       or coalesce((i->>'target_sets')::integer, 0) not between 1 and 20
       or coalesce((i->>'rest_seconds')::integer, 0) not between 0 and 3600
  ) then
    raise exception 'Exercise, reps, sets or rest time is invalid';
  end if;

  update public.workout_programs
     set active = false, updated_at = now()
   where member_id = target_member and active = true;

  insert into public.workout_programs(pt_id, member_id, name, active, starts_on)
  values ((select auth.uid()), target_member, trim(program_name), true, coalesce(program_start, current_date))
  returning id into new_program_id;

  for day_item in select value from jsonb_array_elements(program_days)
  loop
    day_index := day_index + 1;
    insert into public.workout_days(program_id, day_number, title)
    values (new_program_id, day_index, trim(day_item->>'title'))
    returning id into new_day_id;

    item_index := 0;
    for exercise_item in select value from jsonb_array_elements(day_item->'items')
    loop
      insert into public.workout_items(
        day_id, exercise_id, target_sets, target_reps, target_weight, notes, sort_order
      ) values (
        new_day_id,
        (exercise_item->>'exercise_id')::uuid,
        (exercise_item->>'target_sets')::integer,
        trim(exercise_item->>'target_reps'),
        nullif(exercise_item->>'target_weight', '')::numeric,
        nullif(trim(concat_ws(' • ',
          case when coalesce((exercise_item->>'rest_seconds')::integer, 0) > 0
            then 'Dinlenme: ' || (exercise_item->>'rest_seconds') || ' sn' end,
          nullif(trim(exercise_item->>'notes'), ''),
          nullif(trim(exercise_item->>'program_note'), '')
        )), ''),
        item_index
      );
      item_index := item_index + 1;
    end loop;
  end loop;

  return new_program_id;
end;
$function$;
commit;