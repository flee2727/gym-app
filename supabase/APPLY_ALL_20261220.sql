-- Combined one-shot SQL for Supabase SQL Editor (202612200001 through 202612200006).
-- Paste the entire contents into Supabase -> SQL Editor -> New query and click Run.
-- Stored outside supabase/migrations/ so migration tools do not apply it twice.

begin;

-- 202612200001: Add owner-authorized PT appointment creation RPC (direct INSERT on pt_appointments is revoked).
create or replace function public.owner_create_pt_appointment(
  target_member uuid,
  target_pt uuid,
  starts_on timestamptz,
  ends_on timestamptz,
  initial_status text default 'confirmed',
  note text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  new_id uuid;
  safe_status text := coalesce(nullif(trim(initial_status), ''), 'confirmed');
begin
  if (select auth.uid()) is null or not public.is_owner() then
    raise exception 'Owner role required' using errcode = '42501';
  end if;

  if target_member is null or target_pt is null or starts_on is null or ends_on is null then
    raise exception 'Member, PT, start and end times are required' using errcode = '22023';
  end if;

  if ends_on <= starts_on or ends_on - starts_on > interval '8 hours' then
    raise exception 'Invalid appointment time range' using errcode = '22023';
  end if;

  if safe_status not in ('pending', 'confirmed') then
    raise exception 'Initial status must be pending or confirmed' using errcode = '22023';
  end if;

  if length(coalesce(note, '')) > 500 then
    raise exception 'Note too long' using errcode = '22023';
  end if;

  -- Serialize overlapping checks per participant to avoid race conditions.
  perform pg_advisory_xact_lock(hashtextextended('pt_appt_pt:' || target_pt::text, 0));
  perform pg_advisory_xact_lock(hashtextextended('pt_appt_member:' || target_member::text, 0));

  if not exists (
    select 1 from public.profiles p
    where p.id = target_member and p.role = 'member'::public.app_role
  ) then
    raise exception 'Member account not found' using errcode = '22023';
  end if;

  if not exists (
    select 1 from public.profiles p
    where p.id = target_pt and p.role = 'pt'::public.app_role
  ) then
    raise exception 'PT account not found' using errcode = '22023';
  end if;

  if exists (
    select 1 from public.pt_appointments p
    where (p.pt_id = target_pt or p.member_id = target_member)
      and p.status in ('pending', 'confirmed')
      and p.starts_at < ends_on
      and p.ends_at > starts_on
  ) then
    raise exception 'Overlapping appointment exists' using errcode = '23P01';
  end if;

  insert into public.pt_appointments(member_id, pt_id, starts_at, ends_at, status, member_note)
  values (target_member, target_pt, starts_on, ends_on, safe_status, nullif(trim(note), ''))
  returning id into new_id;

  insert into public.audit_log(actor_id, action, resource_type, resource_id, details)
  values (
    (select auth.uid()),
    'create',
    'pt_appointment',
    new_id,
    jsonb_build_object(
      'member_id', target_member,
      'pt_id', target_pt,
      'starts_at', starts_on,
      'ends_at', ends_on,
      'status', safe_status
    )
  );

  return new_id;
end;
$$;

revoke all on function public.owner_create_pt_appointment(uuid, uuid, timestamptz, timestamptz, text, text) from public, anon;
grant execute on function public.owner_create_pt_appointment(uuid, uuid, timestamptz, timestamptz, text, text) to authenticated;

-- 202612200002: Owner-only read RPC listing age/guardian review statuses for member accounts.
create or replace function public.owner_list_age_reviews()
returns table (
  user_id uuid,
  full_name text,
  verified_birth_date date,
  verified_at timestamptz,
  guardian_verified_at timestamptz,
  revoked_at timestamptz,
  review_status text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null or not public.is_owner() then
    raise exception 'Owner role required' using errcode = '42501';
  end if;

  return query
  select
    p.id as user_id,
    p.full_name,
    a.verified_birth_date,
    a.verified_at,
    a.guardian_verified_at,
    a.revoked_at,
    case
      when a.revoked_at is not null then 'revoked'
      when a.verified_by is not null and p.birth_date = a.verified_birth_date and a.verified_birth_date <= (current_date - interval '18 years')::date then 'adult_review_recorded'
      when a.verified_by is not null and p.birth_date = a.verified_birth_date and a.guardian_verified_at is not null then 'guardian_review_recorded'
      else 'pending'
    end as review_status
  from public.profiles p
  left join public.age_verification a on a.user_id = p.id
  where p.role = 'member'::public.app_role
  order by
    case when a.user_id is null or a.revoked_at is not null then 0 else 1 end,
    p.full_name nulls last,
    p.id;
end;
$$;

revoke all on function public.owner_list_age_reviews() from public, anon;
grant execute on function public.owner_list_age_reviews() to authenticated;

-- 202612200003: Owner RPCs for reviewing and updating member account deletion requests.
create or replace function public.owner_list_account_deletion_requests()
returns table(
  user_id uuid,
  full_name text,
  role public.app_role,
  requested_at timestamptz,
  status text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not coalesce(public.is_owner(), false) then
    raise exception 'Owner role required' using errcode = '42501';
  end if;

  return query
  select
    r.user_id,
    p.full_name,
    p.role,
    r.requested_at,
    r.status
  from public.account_deletion_requests r
  left join public.profiles p on p.id = r.user_id
  order by
    case r.status
      when 'pending' then 0
      when 'reviewing' then 1
      when 'completed' then 2
      else 3
    end,
    r.requested_at desc;
end;
$$;

revoke all on function public.owner_list_account_deletion_requests() from public, anon;
grant execute on function public.owner_list_account_deletion_requests() to authenticated;

create or replace function public.owner_update_account_deletion_status(
  target_user uuid,
  next_status text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  previous_status text;
begin
  if not coalesce(public.is_owner(), false) then
    raise exception 'Owner role required' using errcode = '42501';
  end if;

  if target_user is null then
    raise exception 'Target user is required' using errcode = '22023';
  end if;

  if next_status is null or next_status not in ('pending', 'reviewing', 'cancelled', 'completed') then
    raise exception 'Invalid account deletion status' using errcode = '22023';
  end if;

  select r.status into previous_status
  from public.account_deletion_requests r
  where r.user_id = target_user
  for update;

  if not found then
    raise exception 'Account deletion request not found' using errcode = 'P0002';
  end if;

  if previous_status = next_status then
    return;
  end if;

  update public.account_deletion_requests
  set status = next_status
  where user_id = target_user;

  insert into public.audit_log(actor_id, action, resource_type, resource_id, details)
  values (
    auth.uid(),
    'update_status',
    'account_deletion_requests',
    target_user,
    jsonb_build_object('previous_status', previous_status, 'status', next_status)
  );
end;
$$;

revoke all on function public.owner_update_account_deletion_status(uuid, text) from public, anon;
grant execute on function public.owner_update_account_deletion_status(uuid, text) to authenticated;

-- 202612200004: Owner RPCs for profile/role management, revoking age reviews, and viewing strength leaderboard.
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

-- 202612200005: Owner-only audited read RPCs for body_metrics, water_logs, ai_rules.
create or replace function public.owner_list_body_metrics(
  target_member uuid,
  row_limit integer default 100
)
returns table(
  id uuid,
  recorded_at timestamptz,
  weight_kg numeric,
  body_fat_percent numeric,
  waist_cm numeric,
  chest_cm numeric,
  arm_cm numeric,
  thigh_cm numeric,
  note text,
  recorded_by_name text
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  safe_limit integer;
begin
  if auth.uid() is null or not coalesce(public.is_owner(), false) then
    raise exception 'Owner role required' using errcode = '42501';
  end if;

  if target_member is null then
    raise exception 'Target member is required' using errcode = '22023';
  end if;

  safe_limit := greatest(1, least(coalesce(row_limit, 100), 200));

  if not coalesce(public.has_current_health_consent(target_member), false) then
    return;
  end if;

  insert into public.audit_log(actor_id, action, resource_type, resource_id, details)
  values (
    auth.uid(),
    'read_body_metrics',
    'body_metrics',
    target_member,
    jsonb_build_object('limit', safe_limit)
  );

  return query
  select
    bm.id,
    bm.recorded_at,
    bm.weight_kg,
    bm.body_fat_percent,
    bm.waist_cm,
    bm.chest_cm,
    bm.arm_cm,
    bm.thigh_cm,
    bm.note,
    p.full_name as recorded_by_name
  from public.body_metrics bm
  left join public.profiles p on p.id = bm.recorded_by
  where bm.member_id = target_member
  order by bm.recorded_at desc
  limit safe_limit;
end;
$$;

revoke all on function public.owner_list_body_metrics(uuid, integer) from public, anon;
grant execute on function public.owner_list_body_metrics(uuid, integer) to authenticated;

create or replace function public.owner_list_water_logs(
  target_member uuid,
  row_limit integer default 100
)
returns table(
  id uuid,
  amount_ml integer,
  logged_at timestamptz
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  safe_limit integer;
begin
  if auth.uid() is null or not coalesce(public.is_owner(), false) then
    raise exception 'Owner role required' using errcode = '42501';
  end if;

  if target_member is null then
    raise exception 'Target member is required' using errcode = '22023';
  end if;

  safe_limit := greatest(1, least(coalesce(row_limit, 100), 200));

  if not coalesce(public.has_current_health_consent(target_member), false) then
    return;
  end if;

  insert into public.audit_log(actor_id, action, resource_type, resource_id, details)
  values (
    auth.uid(),
    'read_water_logs',
    'water_logs',
    target_member,
    jsonb_build_object('limit', safe_limit)
  );

  return query
  select
    wl.id,
    wl.amount_ml,
    wl.logged_at
  from public.water_logs wl
  where wl.member_id = target_member
  order by wl.logged_at desc
  limit safe_limit;
end;
$$;

revoke all on function public.owner_list_water_logs(uuid, integer) from public, anon;
grant execute on function public.owner_list_water_logs(uuid, integer) to authenticated;

create or replace function public.owner_list_ai_rules(
  target_member uuid
)
returns table(
  id uuid,
  staff_name text,
  target_calories integer,
  restrictions text,
  comment_tone text,
  updated_at timestamptz
)
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not coalesce(public.is_owner(), false) then
    raise exception 'Owner role required' using errcode = '42501';
  end if;

  if target_member is null then
    raise exception 'Target member is required' using errcode = '22023';
  end if;

  if not coalesce(public.has_current_health_consent(target_member), false) then
    return;
  end if;

  insert into public.audit_log(actor_id, action, resource_type, resource_id)
  values (auth.uid(), 'read_ai_rules', 'ai_rules', target_member);

  return query
  select
    ar.id,
    p.full_name as staff_name,
    ar.target_calories,
    ar.restrictions,
    ar.comment_tone,
    ar.updated_at
  from public.ai_rules ar
  left join public.profiles p on p.id = ar.staff_id
  where ar.member_id = target_member
  order by ar.updated_at desc;
end;
$$;

revoke all on function public.owner_list_ai_rules(uuid) from public, anon;
grant execute on function public.owner_list_ai_rules(uuid) to authenticated;

-- 202612200006: Remove unused QR token table after retiring the QR check-in flow.
drop table if exists public.qr_tokens;

commit;
