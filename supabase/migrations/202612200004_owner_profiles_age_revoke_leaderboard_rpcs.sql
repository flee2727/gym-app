-- Owner RPCs for profile/role management, revoking age reviews, and viewing strength leaderboard.
-- Direct UPDATE(role) on profiles and direct age_verification access remain locked down.
begin;

create or replace function public.owner_update_profile(
  target_user uuid,
  next_full_name text,
  next_phone text default null,
  next_role public.app_role default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  old_row public.profiles%rowtype;
  clean_name text;
  clean_phone text;
  resolved_role public.app_role;
begin
  if auth.uid() is null or not coalesce(public.is_owner(), false) then
    raise exception 'Owner role required' using errcode = '42501';
  end if;

  if target_user is null then
    raise exception 'Target user is required' using errcode = '22023';
  end if;

  select * into old_row
  from public.profiles
  where id = target_user
  for update;

  if not found then
    raise exception 'Profile not found' using errcode = 'P0002';
  end if;

  clean_name := btrim(coalesce(next_full_name, ''));
  if char_length(clean_name) < 2 or char_length(clean_name) > 120 then
    raise exception 'Full name must be between 2 and 120 characters' using errcode = '22023';
  end if;

  clean_phone := nullif(btrim(coalesce(next_phone, '')), '');
  if clean_phone is not null and clean_phone !~ '^[+0-9() .-]{7,24}$' then
    raise exception 'Invalid phone format' using errcode = '22023';
  end if;

  resolved_role := coalesce(next_role, old_row.role);

  if resolved_role is distinct from old_row.role then
    if target_user = auth.uid() then
      raise exception 'Own role cannot be changed' using errcode = '42501';
    end if;
    if old_row.role = 'owner'::public.app_role or resolved_role = 'owner'::public.app_role then
      raise exception 'Owner role cannot be assigned or downgraded here' using errcode = '42501';
    end if;
  end if;

  update public.profiles
  set full_name = clean_name,
      phone = clean_phone,
      role = resolved_role
  where id = target_user;

  insert into public.audit_log(actor_id, action, resource_type, resource_id, details)
  values (
    auth.uid(),
    'update_profile',
    'profiles',
    target_user,
    jsonb_build_object(
      'previous_role', old_row.role,
      'next_role', resolved_role,
      'name_changed', old_row.full_name is distinct from clean_name,
      'phone_changed', old_row.phone is distinct from clean_phone
    )
  );
end;
$$;

revoke all on function public.owner_update_profile(uuid, text, text, public.app_role) from public, anon;
grant execute on function public.owner_update_profile(uuid, text, text, public.app_role) to authenticated;

create or replace function public.owner_revoke_age_review(target_user uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not coalesce(public.is_owner(), false) or target_user = auth.uid() then
    raise exception 'Authorized owner required' using errcode = '42501';
  end if;

  if target_user is null then
    raise exception 'Target user is required' using errcode = '22023';
  end if;

  update public.age_verification
  set revoked_at = now()
  where user_id = target_user
    and revoked_at is null;

  if not found then
    raise exception 'Active age verification record not found' using errcode = 'P0002';
  end if;

  insert into public.audit_log(actor_id, action, resource_type, resource_id)
  values (auth.uid(), 'age_review_revoked', 'age_verification', target_user);
end;
$$;

revoke all on function public.owner_revoke_age_review(uuid) from public, anon;
grant execute on function public.owner_revoke_age_review(uuid) to authenticated;

create or replace function public.owner_strength_leaderboard(
  target_exercise uuid,
  window_days integer default 30
)
returns table(
  leaderboard_rank bigint,
  full_name text,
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
    select distinct on (l.member_id)
      l.member_id,
      l.weight as best_weight,
      l.reps,
      l.performed_at as recorded_at
    from public.workout_logs l
    join public.profiles p on p.id = l.member_id and p.role = 'member'::public.app_role
    where l.exercise_id = target_exercise
      and l.performed_at >= now() - make_interval(days => window_days)
    order by l.member_id, l.weight desc, l.performed_at desc
  )
  select
    row_number() over (order by b.best_weight desc, b.recorded_at desc),
    p.full_name,
    b.best_weight,
    b.reps,
    b.recorded_at
  from best b
  join public.profiles p on p.id = b.member_id
  order by b.best_weight desc, b.recorded_at desc
  limit 50;
end;
$$;

revoke all on function public.owner_strength_leaderboard(uuid, integer) from public, anon;
grant execute on function public.owner_strength_leaderboard(uuid, integer) to authenticated;

commit;
