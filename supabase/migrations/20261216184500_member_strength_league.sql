-- Shared PT authority and opt-in member strength league.
begin;

-- PTs can create/manage the plans they own for any member in this gym.
drop policy if exists workout_programs_pt_manage on public.workout_programs;
create policy workout_programs_pt_manage
on public.workout_programs for all to authenticated
using (
  pt_id = (select auth.uid())
  and public.current_app_role() = 'pt'::public.app_role
  and exists (select 1 from public.profiles m where m.id = member_id and m.role = 'member'::public.app_role)
)
with check (
  pt_id = (select auth.uid())
  and public.current_app_role() = 'pt'::public.app_role
  and exists (select 1 from public.profiles m where m.id = member_id and m.role = 'member'::public.app_role)
);

drop policy if exists workout_days_pt_manage on public.workout_days;
create policy workout_days_pt_manage
on public.workout_days for all to authenticated
using (
  exists (select 1 from public.workout_programs p
    where p.id = program_id and p.pt_id = (select auth.uid()))
)
with check (
  exists (select 1 from public.workout_programs p
    where p.id = program_id and p.pt_id = (select auth.uid()))
);

drop policy if exists workout_items_pt_manage on public.workout_items;
create policy workout_items_pt_manage
on public.workout_items for all to authenticated
using (
  exists (select 1 from public.workout_days d
    join public.workout_programs p on p.id = d.program_id
    where d.id = day_id and p.pt_id = (select auth.uid()))
)
with check (
  exists (select 1 from public.workout_days d
    join public.workout_programs p on p.id = d.program_id
    where d.id = day_id and p.pt_id = (select auth.uid()))
);

drop policy if exists workout_logs_read_related on public.workout_logs;
create policy workout_logs_read_related
on public.workout_logs for select to authenticated
using (
  member_id = (select auth.uid())
  or public.is_owner()
  or exists (select 1 from public.workout_programs p
    where p.member_id = workout_logs.member_id and p.pt_id = (select auth.uid()))
);

create table if not exists public.member_leaderboard_settings (
  member_id uuid primary key references public.profiles(id) on delete cascade,
  display_name text not null check (char_length(trim(display_name)) between 2 and 24),
  show_strength boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.member_leaderboard_settings enable row level security;

drop policy if exists leaderboard_settings_read_own on public.member_leaderboard_settings;
create policy leaderboard_settings_read_own
on public.member_leaderboard_settings for select to authenticated
using (member_id = (select auth.uid()));

drop policy if exists leaderboard_settings_insert_own on public.member_leaderboard_settings;
create policy leaderboard_settings_insert_own
on public.member_leaderboard_settings for insert to authenticated
with check (
  member_id = (select auth.uid())
  and public.current_app_role() = 'member'::public.app_role
);

drop policy if exists leaderboard_settings_update_own on public.member_leaderboard_settings;
create policy leaderboard_settings_update_own
on public.member_leaderboard_settings for update to authenticated
using (member_id = (select auth.uid()))
with check (
  member_id = (select auth.uid())
  and public.current_app_role() = 'member'::public.app_role
);

grant select, insert, update on public.member_leaderboard_settings to authenticated;

create or replace function public.get_member_strength_leaderboard(
  target_exercise uuid,
  window_days integer default 30
)
returns table (
  leaderboard_rank bigint,
  display_name text,
  best_weight numeric,
  reps integer,
  recorded_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if public.current_app_role() is distinct from 'member'::public.app_role then
    raise exception 'Member role required' using errcode = '42501';
  end if;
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
$$;

revoke all on function public.get_member_strength_leaderboard(uuid, integer) from public, anon;
grant execute on function public.get_member_strength_leaderboard(uuid, integer) to authenticated;

commit;
