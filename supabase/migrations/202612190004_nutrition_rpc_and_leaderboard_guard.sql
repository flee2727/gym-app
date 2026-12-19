begin;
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
$function$
;
CREATE OR REPLACE FUNCTION public.get_member_strength_leaderboard(target_exercise uuid, window_days integer DEFAULT 30)
 RETURNS TABLE(leaderboard_rank bigint, display_name text, best_weight numeric, reps integer, recorded_at timestamp with time zone)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if public.current_app_role() is distinct from 'member'::public.app_role then
    raise exception 'Member role required' using errcode = '42501';
  end if;
  -- No verified-age registry exists yet: fail closed until verification is implemented.
  return;
  if window_days not between 7 and 90 then
    raise exception 'Leaderboard window must be between 7 and 90 days';
  end if;
  if not exists (select 1 from public.exercises e where e.id = target_exercise) then
    raise exception 'Exercise not found';
  end if;

  return query
  with best as (
    select l.member_id,
           max(l.weight) as best_weight,
           (array_agg(l.reps order by l.weight desc, l.performed_at desc))[1] as reps,
           max(l.performed_at) filter (
             where l.weight = (select max(l2.weight) from public.workout_logs l2
               where l2.member_id = l.member_id and l2.exercise_id = target_exercise
                 and l2.performed_at >= now() - make_interval(days => window_days))
           ) as recorded_at
    from public.workout_logs l
    join public.member_leaderboard_settings s
      on s.member_id = l.member_id and s.show_strength = true
    join public.profiles p on p.id = l.member_id and p.role = 'member'::public.app_role
    where l.exercise_id = target_exercise
      and l.performed_at >= now() - make_interval(days => window_days)
    group by l.member_id
  )
  select row_number() over (order by b.best_weight desc, b.recorded_at desc),
         s.display_name, b.best_weight, b.reps, b.recorded_at
  from best b
  join public.member_leaderboard_settings s on s.member_id = b.member_id
  order by b.best_weight desc, b.recorded_at desc
  limit 50;
end;
$function$
;
commit;