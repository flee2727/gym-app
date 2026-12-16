-- Stage 15: fail-closed authorization for privileged RPCs.
begin;

create or replace function public.reception_checkin(target_member uuid)
returns uuid language plpgsql security definer set search_path=''
as $$
declare created_id uuid;
begin
  if (select auth.uid()) is null
     or (public.current_app_role() is distinct from 'reception'::public.app_role and not public.is_owner()) then
    raise exception 'Reception or owner role required' using errcode='42501';
  end if;
  if not exists(select 1 from public.profiles p where p.id=target_member and p.role='member'::public.app_role) then
    raise exception 'Member account not found';
  end if;
  if not exists(
    select 1 from public.memberships m
    where m.member_id=target_member and m.status='active'::public.membership_status
      and m.starts_at<=now() and m.ends_at>now()
  ) then raise exception 'No valid active membership'; end if;
  insert into public.checkins(member_id) values(target_member) returning id into created_id;
  return created_id;
end;
$$;

create or replace function public.reception_checkout(target_checkin uuid)
returns timestamptz language plpgsql security definer set search_path=''
as $$
declare checkout_time timestamptz:=now(); affected integer;
begin
  if (select auth.uid()) is null
     or (public.current_app_role() is distinct from 'reception'::public.app_role and not public.is_owner()) then
    raise exception 'Reception or owner role required' using errcode='42501';
  end if;
  update public.checkins set checked_out_at=checkout_time
  where id=target_checkin and checked_out_at is null;
  get diagnostics affected=row_count;
  if affected<>1 then raise exception 'Open check-in not found'; end if;
  return checkout_time;
end;
$$;

create or replace function public.mark_group_class_attendance(target_booking uuid, attendance_status text)
returns text language plpgsql security definer set search_path=''
as $$
declare booking_row public.class_bookings%rowtype; class_row public.group_classes%rowtype;
begin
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
    or class_row.instructor_id=(select auth.uid()),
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
$$;

create or replace function public.get_reception_daily_report(report_day date default current_date)
returns table(checkins_count bigint,checkouts_count bigint,unique_members bigint,currently_inside bigint)
language plpgsql stable security definer set search_path=''
as $$
declare local_start timestamptz; local_end timestamptz;
begin
  if (select auth.uid()) is null or not coalesce(
    public.is_owner() or public.current_app_role()='reception'::public.app_role,
    false
  ) then
    raise exception 'Reception or owner role required' using errcode='42501';
  end if;
  if report_day is null then raise exception 'Report date is required'; end if;
  local_start:=report_day::timestamp at time zone 'Europe/Istanbul';
  local_end:=(report_day+1)::timestamp at time zone 'Europe/Istanbul';
  return query
  select count(*) filter(where c.checked_in_at>=local_start and c.checked_in_at<local_end),
         count(*) filter(where c.checked_out_at>=local_start and c.checked_out_at<local_end),
         count(distinct c.member_id) filter(where c.checked_in_at>=local_start and c.checked_in_at<local_end),
         (select count(*) from public.checkins x where x.checked_out_at is null)
  from public.checkins c;
end;
$$;

create or replace function public.get_group_attendance_report(from_day date,to_day date)
returns table(class_id uuid,class_title text,starts_at timestamptz,capacity integer,booked_count bigint,attended_count bigint,no_show_count bigint,cancelled_count bigint)
language plpgsql stable security definer set search_path=''
as $$
declare local_start timestamptz; local_end timestamptz;
begin
  if (select auth.uid()) is null or not coalesce(
    public.is_owner() or public.current_app_role()='reception'::public.app_role,
    false
  ) then
    raise exception 'Reception or owner role required' using errcode='42501';
  end if;
  if from_day is null or to_day is null or to_day<from_day or to_day-from_day>366 then
    raise exception 'Invalid date range';
  end if;
  local_start:=from_day::timestamp at time zone 'Europe/Istanbul';
  local_end:=(to_day+1)::timestamp at time zone 'Europe/Istanbul';
  return query
  select c.id,c.title,c.starts_at,c.capacity,
    count(b.id) filter(where b.status='booked'),
    count(b.id) filter(where b.status='attended'),
    count(b.id) filter(where b.status='no_show'),
    count(b.id) filter(where b.status='cancelled')
  from public.group_classes c
  left join public.class_bookings b on b.class_id=c.id
  where c.starts_at>=local_start and c.starts_at<local_end
  group by c.id,c.title,c.starts_at,c.capacity
  order by c.starts_at desc;
end;
$$;

create or replace function public.member_request_pt_appointment(
  target_pt uuid,appointment_start timestamptz,member_message text default null
)
returns uuid language plpgsql security definer set search_path=''
as $$
declare new_id uuid; appointment_end timestamptz; local_start timestamp; local_end timestamp; day_number integer;
begin
  if (select auth.uid()) is null
     or public.current_app_role() is distinct from 'member'::public.app_role then
    raise exception 'Member role required' using errcode='42501';
  end if;
  if appointment_start is null or appointment_start<=now() or appointment_start>now()+interval '90 days' then
    raise exception 'Appointment date is outside the allowed range';
  end if;
  if not exists(select 1 from public.pt_assignments a
    where a.staff_id=target_pt and a.member_id=(select auth.uid())
      and a.staff_role='pt'::public.app_role and a.active) then
    raise exception 'This PT is not assigned to the member' using errcode='42501';
  end if;
  appointment_end:=appointment_start+interval '60 minutes';
  perform pg_advisory_xact_lock(hashtextextended('pt:'||target_pt::text,0));
  perform pg_advisory_xact_lock(hashtextextended('member:'||(select auth.uid())::text,0));
  if not exists(select 1 from public.memberships m
    where m.member_id=(select auth.uid()) and m.status='active'::public.membership_status
      and m.starts_at<=appointment_start and m.ends_at>=appointment_end) then
    raise exception 'An active membership covering the appointment is required';
  end if;
  local_start:=appointment_start at time zone 'Europe/Istanbul';
  local_end:=appointment_end at time zone 'Europe/Istanbul';
  if local_end::date<>local_start::date then raise exception 'Appointment cannot cross midnight'; end if;
  day_number:=extract(isodow from local_start)::integer;
  if not exists(select 1 from public.staff_availability a
    where a.staff_id=target_pt and a.active and a.weekday=day_number
      and local_start::time>=a.starts_at and local_end::time<=a.ends_at) then
    raise exception 'Selected time is outside published PT availability';
  end if;
  if exists(select 1 from public.pt_appointments p
    where (p.pt_id=target_pt or p.member_id=(select auth.uid()))
      and p.status in ('pending','confirmed')
      and p.starts_at<appointment_end and p.ends_at>appointment_start) then
    raise exception 'PT already has an appointment at this time';
  end if;
  insert into public.pt_appointments(member_id,pt_id,starts_at,ends_at,status,member_note)
  values((select auth.uid()),target_pt,appointment_start,appointment_end,'pending',nullif(trim(member_message),''))
  returning id into new_id;
  return new_id;
end;
$$;

create or replace function public.complete_member_onboarding(
  p_health_answers jsonb,p_health_consent boolean,p_kvkk_version text,p_signed_name text
)
returns void language plpgsql security definer set search_path=''
as $$
declare
  v_member_id uuid := (select auth.uid());
  current_notice_version text;
  safe_answers jsonb;
  field_name text;
begin
  if v_member_id is null or public.current_app_role() is distinct from 'member'::public.app_role then
    raise exception 'Member role required' using errcode='42501';
  end if;
  if p_health_consent is null then raise exception 'Health consent choice is required'; end if;
  if length(trim(coalesce(p_signed_name,'')))<3 then raise exception 'A valid member name is required'; end if;
  if jsonb_typeof(coalesce(p_health_answers,'{}'::jsonb))<>'object' then
    raise exception 'Health answers must be an object';
  end if;
  select gs.kvkk_notice_version into current_notice_version
  from public.gym_settings gs
  where gs.kvkk_notice is not null and length(trim(gs.kvkk_notice))>=100
  order by gs.created_at limit 1;
  if current_notice_version is null or p_kvkk_version is distinct from current_notice_version then
    raise exception 'Current business KVKK notice must be acknowledged';
  end if;
  safe_answers:=jsonb_build_object(
    'sport_history',p_health_answers->'sport_history',
    'health_data_shared',p_health_consent,
    'intake_version',2
  );
  if p_health_consent then
    foreach field_name in array array[
      'heart_condition','blood_pressure','diabetes','asthma','joint_back_issue',
      'regular_medication','other_condition','none','prefer_not_to_say','other_condition_note'
    ] loop
      if p_health_answers ? field_name then
        safe_answers:=safe_answers||jsonb_build_object(field_name,p_health_answers->field_name);
      end if;
    end loop;
  end if;
  insert into public.health_forms(member_id,answers,risk_level,submitted_at)
  values(v_member_id,safe_answers,'unknown',now())
  on conflict(member_id) do update
    set answers=excluded.answers,risk_level='unknown',submitted_at=excluded.submitted_at;
  insert into public.consents(member_id,consent_kind,version,accepted,accepted_at)
  values
    (v_member_id,'kvkk'::public.consent_type,current_notice_version,true,now()),
    (v_member_id,'health_data'::public.consent_type,'v1.1',p_health_consent,
      case when p_health_consent then now() else null end);
  insert into public.contracts(member_id,contract_version,contract_text_hash,signature_data,signed_at)
  values(v_member_id,'draft-v1.1',
    '05f403034a19651bb0baf13163ad19ce8c0252fe4afeaefbfab10588997748e',
    trim(p_signed_name),now());
end;
$$;

revoke all on function public.reception_checkin(uuid) from public;
revoke all on function public.reception_checkout(uuid) from public;
revoke all on function public.mark_group_class_attendance(uuid,text) from public;
revoke all on function public.get_reception_daily_report(date) from public;
revoke all on function public.get_group_attendance_report(date,date) from public;
revoke all on function public.member_request_pt_appointment(uuid,timestamptz,text) from public;
revoke all on function public.complete_member_onboarding(jsonb,boolean,text,text) from public;
grant execute on function public.reception_checkin(uuid) to authenticated;
grant execute on function public.reception_checkout(uuid) to authenticated;
grant execute on function public.mark_group_class_attendance(uuid,text) to authenticated;
grant execute on function public.get_reception_daily_report(date) to authenticated;
grant execute on function public.get_group_attendance_report(date,date) to authenticated;
grant execute on function public.member_request_pt_appointment(uuid,timestamptz,text) to authenticated;
grant execute on function public.complete_member_onboarding(jsonb,boolean,text,text) to authenticated;

commit;
