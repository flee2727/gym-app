begin;
-- Read-only operational schedule projection: never expose notes, health,
-- contact details, or member identities to unrelated personnel.
create or replace function public.team_staff_calendar(from_day date, to_day date)
returns table(category text, staff_name text, begins timestamptz, finishes timestamptz, title text, status text)
language plpgsql stable security definer set search_path=''
as $$
declare actor uuid := (select auth.uid());
  role_name public.app_role := public.current_app_role();
  window_start timestamptz := from_day::timestamp at time zone 'Europe/Istanbul';
  window_end timestamptz := to_day::timestamp at time zone 'Europe/Istanbul';
begin
  if actor is null or role_name is null or role_name not in ('owner','reception','pt','dietitian') then
    raise exception 'Staff role required' using errcode='42501';
  end if;
  if from_day is null or to_day is null or to_day <= from_day or to_day-from_day > 7 then
    raise exception 'Invalid calendar window';
  end if;
  return query
  select q.kind, q.person, q.begin_time, q.end_time, q.caption, q.state from (
    select 'Vardiya'::text kind, p.full_name::text person, s.starts_at begin_time, s.ends_at end_time,
      null::text caption, null::text state from public.staff_shifts s join public.profiles p on p.id=s.staff_id
    union all
    select 'İzin', p.full_name, l.starts_on::timestamp at time zone 'Europe/Istanbul',
      (l.ends_on+1)::timestamp at time zone 'Europe/Istanbul', null::text, null::text
      from public.staff_leave_requests l join public.profiles p on p.id=l.staff_id where l.status='approved'
    union all
    select 'Grup dersi',coalesce(p.full_name,'Personel'),c.starts_at,c.ends_at,c.title,null::text
      from public.group_classes c left join public.profiles p on p.id=c.instructor_id where c.active
    union all
    select 'Randevu',p.full_name,a.starts_at,a.ends_at,
      case when role_name in ('owner','reception') or a.pt_id=actor then coalesce(m.full_name,'Danışan') else 'Birebir ders' end,
      a.status
      from public.pt_appointments a join public.profiles p on p.id=a.pt_id
      left join public.profiles m on m.id=a.member_id where a.status in ('pending','confirmed','completed')
  ) q where q.begin_time < window_end and q.end_time > window_start
  order by q.begin_time;
end $$;
revoke all on function public.team_staff_calendar(date,date) from public,anon,authenticated;
grant execute on function public.team_staff_calendar(date,date) to authenticated;

-- PTs may schedule only their own assigned member into published hours.
create or replace function public.staff_plan_pt_appointment(target_member uuid, appointment_start timestamptz)
returns uuid language plpgsql security definer set search_path=''
as $$
declare actor uuid := (select auth.uid()); new_id uuid;
  appointment_end timestamptz := appointment_start + interval '60 minutes';
  local_start timestamp := appointment_start at time zone 'Europe/Istanbul';
  local_end timestamp := appointment_end at time zone 'Europe/Istanbul';
begin
  if actor is null or public.current_app_role() is distinct from 'pt'::public.app_role then
    raise exception 'PT role required' using errcode='42501';
  end if;
  if appointment_start is null or appointment_start <= now() or appointment_start > now()+interval '90 days' then
    raise exception 'Appointment date is outside the allowed range';
  end if;
  if not exists(select 1 from public.pt_assignments a where a.staff_id=actor and a.member_id=target_member
    and a.staff_role='pt' and a.active and a.starts_on<=local_start::date and (a.ends_on is null or a.ends_on>=local_start::date)) then
    raise exception 'This PT is not assigned to the member' using errcode='42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('pt:'||actor::text,0));
  perform pg_advisory_xact_lock(hashtextextended('member:'||target_member::text,0));
  if not exists(select 1 from public.memberships m where m.member_id=target_member and m.status='active'
    and m.starts_at<=appointment_start and m.ends_at>=appointment_end) then
    raise exception 'An active membership covering the appointment is required';
  end if;
  if local_start::date<>local_end::date or not exists(select 1 from public.staff_availability a
    where a.staff_id=actor and a.active and a.weekday=extract(isodow from local_start)::int
    and local_start::time>=a.starts_at and local_end::time<=a.ends_at) then
    raise exception 'Selected time is outside published PT availability';
  end if;
  if exists(select 1 from public.pt_appointments a where (a.pt_id=actor or a.member_id=target_member)
      and a.status in ('pending','confirmed') and a.starts_at<appointment_end and a.ends_at>appointment_start)
    or exists(select 1 from public.group_classes c where c.instructor_id=actor and c.active
      and c.starts_at<appointment_end and c.ends_at>appointment_start)
    or exists(select 1 from public.staff_leave_requests l where l.staff_id=actor and l.status='approved'
      and local_start::date between l.starts_on and l.ends_on) then
    raise exception 'PT already has an appointment at this time' using errcode='23P01';
  end if;
  insert into public.pt_appointments(member_id,pt_id,starts_at,ends_at,status)
    values(target_member,actor,appointment_start,appointment_end,'confirmed') returning id into new_id;
  return new_id;
end $$;
revoke all on function public.staff_plan_pt_appointment(uuid,timestamptz) from public,anon,authenticated;
grant execute on function public.staff_plan_pt_appointment(uuid,timestamptz) to authenticated;
commit;
