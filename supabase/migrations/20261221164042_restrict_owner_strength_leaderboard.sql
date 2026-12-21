-- The owner-facing league must follow the same opt-in and adult-verification
-- boundaries as the member-facing league and use the chosen display name.
create or replace function public.owner_strength_leaderboard(target_exercise uuid, window_days integer default 30)
returns table(leaderboard_rank bigint, full_name text, best_weight numeric, reps integer, recorded_at timestamptz)
language plpgsql stable security definer set search_path = ''
as $$
begin
  if auth.uid() is null or not coalesce(public.is_owner(), false) then
    raise exception 'Owner role required' using errcode = '42501';
  end if;
  if window_days is null or window_days not between 7 and 365 then
    raise exception 'Leaderboard window must be between 7 and 365 days' using errcode = '22023';
  end if;
  if target_exercise is null or not exists (select 1 from public.exercises e where e.id = target_exercise) then
    raise exception 'Exercise not found' using errcode = 'P0002';
  end if;
  return query
  with best as (
    select distinct on (l.member_id) l.member_id, s.display_name,
      l.weight as best_weight, l.reps, l.performed_at as recorded_at
    from public.workout_logs l
    join public.member_leaderboard_settings s on s.member_id = l.member_id and s.show_strength
    join public.profiles p on p.id = l.member_id and p.role = 'member'::public.app_role
    join public.age_verification a on a.user_id = p.id and a.verified_birth_date = p.birth_date
      and a.revoked_at is null and a.verified_by is not null
      and a.verified_birth_date <= (current_date - interval '18 years')::date
    where l.exercise_id = target_exercise and l.weight > 0
      and l.performed_at >= now() - make_interval(days => window_days)
    order by l.member_id, l.weight desc, l.performed_at desc
  )
  select row_number() over (order by b.best_weight desc, b.recorded_at desc),
    b.display_name, b.best_weight, b.reps, b.recorded_at
  from best b order by b.best_weight desc, b.recorded_at desc limit 50;
end;
$$;
revoke all on function public.owner_strength_leaderboard(uuid, integer) from public, anon;
grant execute on function public.owner_strength_leaderboard(uuid, integer) to authenticated;
