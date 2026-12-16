-- Additive achievement system. Awards are calculated server-side from existing workout logs.
create table if not exists public.achievement_definitions (
  achievement_key text primary key,
  title text not null,
  description text not null,
  icon_name text not null default 'trophy',
  metric text not null check (metric in ('workout_count', 'workout_days')),
  threshold integer not null check (threshold > 0),
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.member_achievements (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references public.profiles(id) on delete cascade,
  achievement_key text not null references public.achievement_definitions(achievement_key),
  evidence_count integer not null check (evidence_count > 0),
  awarded_at timestamptz not null default now(),
  unique (member_id, achievement_key)
);

alter table public.achievement_definitions enable row level security;
alter table public.member_achievements enable row level security;

drop policy if exists achievement_definitions_read_active on public.achievement_definitions;
create policy achievement_definitions_read_active
  on public.achievement_definitions for select to authenticated
  using (active = true);

drop policy if exists member_achievements_read_own on public.member_achievements;
create policy member_achievements_read_own
  on public.member_achievements for select to authenticated
  using (member_id = (select auth.uid()));

revoke all on public.achievement_definitions from anon, authenticated;
revoke all on public.member_achievements from anon, authenticated;
grant select on public.achievement_definitions to authenticated;
grant select on public.member_achievements to authenticated;

insert into public.achievement_definitions
  (achievement_key, title, description, icon_name, metric, threshold)
values
  ('first_workout', 'İlk Adım', 'İlk antrenman kaydını tamamladın.', 'flag', 'workout_count', 1),
  ('five_workouts', 'İstikrar', 'Beş antrenman kaydına ulaştın.', 'medal', 'workout_count', 5),
  ('ten_workouts', 'Güçlü Seri', 'On antrenman kaydını tamamladın.', 'trophy', 'workout_count', 10),
  ('three_active_days', 'Ritmini Bul', 'Üç farklı günde antrenman yaptın.', 'calendar-check', 'workout_days', 3)
on conflict (achievement_key) do update set
  title = excluded.title,
  description = excluded.description,
  icon_name = excluded.icon_name,
  metric = excluded.metric,
  threshold = excluded.threshold,
  active = true;

create or replace function public.evaluate_member_achievements()
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_member uuid := auth.uid();
  v_role public.app_role;
  v_workout_count integer := 0;
  v_workout_days integer := 0;
  v_awarded integer := 0;
begin
  if v_member is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select role into v_role from public.profiles where id = v_member;
  if v_role is distinct from 'member'::public.app_role then
    raise exception 'Member role required' using errcode = '42501';
  end if;

  select count(*)::integer,
         count(distinct (performed_at at time zone 'UTC')::date)::integer
    into v_workout_count, v_workout_days
    from public.workout_logs
   where member_id = v_member;

  with eligible as (
    select achievement_key,
           case metric
             when 'workout_count' then v_workout_count
             when 'workout_days' then v_workout_days
           end as evidence
      from public.achievement_definitions
     where active = true
       and case metric
             when 'workout_count' then v_workout_count >= threshold
             when 'workout_days' then v_workout_days >= threshold
             else false
           end
  )
  insert into public.member_achievements (member_id, achievement_key, evidence_count)
  select v_member, achievement_key, evidence from eligible
  on conflict (member_id, achievement_key) do nothing;

  get diagnostics v_awarded = row_count;
  return v_awarded;
end;
$$;

revoke all on function public.evaluate_member_achievements() from public, anon;
grant execute on function public.evaluate_member_achievements() to authenticated;
