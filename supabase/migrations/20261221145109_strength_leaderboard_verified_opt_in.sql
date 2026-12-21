begin;
-- Only consenting, verified adults may view and appear in the shared league.
-- The existing workout logs stay private; this RPC returns only the selected
-- exercise's best result and the explicitly chosen display name.
create or replace function public.get_member_strength_leaderboard(
  target_exercise uuid, window_days integer default 30
) returns table(leaderboard_rank bigint, display_name text, best_weight numeric,
                reps integer, recorded_at timestamptz)
language plpgsql stable security definer set search_path = '' as $$
begin
  if auth.uid() is null or public.current_app_role() is distinct from 'member'::public.app_role then
    raise exception 'Member role required' using errcode='42501';
  end if;
  if not exists (
    select 1 from public.member_leaderboard_settings s
    where s.member_id = auth.uid() and s.show_strength
  ) or not exists (
    select 1 from public.age_verification a join public.profiles p on p.id=a.user_id
    where a.user_id=auth.uid() and a.revoked_at is null and a.verified_by is not null
      and a.verified_birth_date=p.birth_date
      and a.verified_birth_date <= (current_date - interval '18 years')::date
  ) then
    raise exception 'Verified adult participation required' using errcode='42501';
  end if;
  if window_days is null or window_days not between 7 and 90 then
    raise exception 'Invalid leaderboard period' using errcode='22023';
  end if;
  if target_exercise is null or not exists (select 1 from public.exercises e where e.id=target_exercise) then
    raise exception 'Exercise not found' using errcode='22023';
  end if;
  return query
  with eligible_logs as (
    select l.member_id, l.weight, l.reps, l.performed_at,
           row_number() over (partition by l.member_id order by l.weight desc, l.performed_at desc, l.id desc) as item_rank
    from public.workout_logs l
    join public.member_leaderboard_settings s on s.member_id=l.member_id and s.show_strength
    join public.profiles p on p.id=l.member_id and p.role='member'::public.app_role
    join public.age_verification a on a.user_id=p.id and a.revoked_at is null and a.verified_by is not null
      and a.verified_birth_date=p.birth_date
      and a.verified_birth_date <= (current_date - interval '18 years')::date
    where l.exercise_id=target_exercise and l.performed_at >= now()-make_interval(days=>window_days)
      and l.performed_at <= now() and l.weight > 0
  )
  select row_number() over (order by e.weight desc, e.performed_at desc, e.member_id),
         s.display_name, e.weight, e.reps, e.performed_at
  from eligible_logs e join public.member_leaderboard_settings s on s.member_id=e.member_id
  where e.item_rank=1
  order by e.weight desc, e.performed_at desc, e.member_id limit 50;
end;
$$;
revoke all on function public.get_member_strength_leaderboard(uuid,integer) from public, anon;
grant execute on function public.get_member_strength_leaderboard(uuid,integer) to authenticated;
commit;
