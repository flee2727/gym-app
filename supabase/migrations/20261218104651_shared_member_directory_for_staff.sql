-- Shared member directory for authorized staff, without exposing health records.
begin;

drop policy if exists profiles_select_staff_member_directory on public.profiles;
create policy profiles_select_staff_member_directory
on public.profiles
for select to authenticated
using (
  role = 'member'::public.app_role
  and public.current_app_role() in (
    'pt'::public.app_role,
    'dietitian'::public.app_role,
    'reception'::public.app_role
  )
);

-- PTs may assign an individualized workout program to any member in the gym.
-- Workout history and health forms keep their separate RLS boundaries.
create or replace function public.create_individual_workout_program(
  target_member uuid,
  program_name text,
  program_start date,
  program_days jsonb
) returns uuid
language plpgsql
security definer
set search_path = ''
as $$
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

  if public.current_app_role() is distinct from 'pt'::public.app_role then
    raise exception 'PT role required' using errcode = '42501';
  end if;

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
  ) then
    raise exception 'Every training day needs a title and at least one exercise';
  end if;

  if exists (
    select 1
    from jsonb_array_elements(program_days) d,
         jsonb_array_elements(d->'items') i
    where nullif(i->>'exercise_id', '') is null
       or nullif(i->>'target_reps', '') is null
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
$$;

revoke all on function public.create_individual_workout_program(uuid, text, date, jsonb) from public, anon;
grant execute on function public.create_individual_workout_program(uuid, text, date, jsonb) to authenticated;

commit;
