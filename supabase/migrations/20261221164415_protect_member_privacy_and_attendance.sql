-- Limit PT-assignment status to the member and staff authorised for that member.
-- Nutrition RLS policies call this helper for the signed-in member.
create or replace function public.member_has_active_pt(target_member uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select case
    when (select auth.uid()) is null or target_member is null then false
    when (select auth.uid()) <> target_member
      and not coalesce(public.is_owner(), false)
      and not coalesce(public.has_active_assignment(target_member), false)
    then false
    else exists (
      select 1 from public.pt_assignments a
      join public.profiles p on p.id = a.staff_id and p.role = 'pt'::public.app_role
      where a.member_id = target_member and a.staff_role = 'pt'::public.app_role
        and a.active and a.starts_on <= current_date
        and (a.ends_on is null or a.ends_on >= current_date)
    )
  end;
$$;
revoke all on function public.member_has_active_pt(uuid) from public, anon;
grant execute on function public.member_has_active_pt(uuid) to authenticated;
CREATE OR REPLACE FUNCTION public.mark_group_class_attendance(target_booking uuid, attendance_status text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare booking_row public.class_bookings%rowtype; class_row public.group_classes%rowtype;
begin
  -- Reject callers before looking up or locking any booking.
  if (select auth.uid()) is null or not coalesce(
    public.current_app_role() in ('owner'::public.app_role, 'reception'::public.app_role, 'pt'::public.app_role), false
  ) then
    raise exception 'Not authorized to manage this class attendance' using errcode='42501';
  end if;
  if attendance_status is null or attendance_status not in ('attended','no_show') then
    raise exception 'Invalid attendance status';
  end if;
  select b.* into booking_row from public.class_bookings b where b.id=target_booking for update;
  if not found then raise exception 'Booking not found'; end if;
  select c.* into class_row from public.group_classes c where c.id=booking_row.class_id;
  if not found then raise exception 'Class not found'; end if;
  if (select auth.uid()) is null or not coalesce(
    public.is_owner()
    or public.current_app_role()='reception'::public.app_role
    or (class_row.instructor_id=(select auth.uid()) and public.current_app_role()='pt'::public.app_role),
    false
  ) then
    raise exception 'Not authorized to manage this class attendance' using errcode='42501';
  end if;
  if booking_row.status<>'booked' then raise exception 'Only active bookings can be marked'; end if;
  update public.class_bookings set status=attendance_status where id=target_booking;
  insert into public.audit_log(actor_id,action,resource_type,resource_id,details)
  values((select auth.uid()),'update','class_attendance',target_booking,
    jsonb_build_object('class_id',booking_row.class_id,'member_id',booking_row.member_id,'status',attendance_status));
  return attendance_status;
end;
$function$
;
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
