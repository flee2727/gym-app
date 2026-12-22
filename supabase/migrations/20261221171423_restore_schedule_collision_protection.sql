begin;
-- Serialize schedule edits per staff member, with the same lock for every
-- affected table. Shifts may contain appointments/classes; leave may not.
create or replace function h2h_audit_private.guard_staff_schedule()
returns trigger language plpgsql security definer set search_path='' as $$
declare
  staff uuid;
  slot_start timestamptz;
  slot_end timestamptz;
begin
  case tg_table_name
    when 'staff_shifts' then staff:=new.staff_id; slot_start:=new.starts_at; slot_end:=new.ends_at;
    when 'staff_leave_requests' then
      if new.status<>'approved' then return new; end if;
      staff:=new.staff_id;
      slot_start:=new.starts_on::timestamp at time zone 'Europe/Istanbul';
      slot_end:=(new.ends_on+1)::timestamp at time zone 'Europe/Istanbul';
    when 'group_classes' then
      if not new.active or new.instructor_id is null then return new; end if;
      staff:=new.instructor_id; slot_start:=new.starts_at; slot_end:=new.ends_at;
    when 'pt_appointments' then
      if new.status not in ('pending','confirmed') then return new; end if;
      staff:=new.pt_id; slot_start:=new.starts_at; slot_end:=new.ends_at;
    else raise exception 'Unsupported schedule table';
  end case;
  perform pg_advisory_xact_lock(hashtextextended('staff-schedule:'||staff::text,0));

  if exists(select 1 from public.staff_leave_requests l where l.staff_id=staff and l.status='approved'
    and (tg_table_name<>'staff_leave_requests' or l.id<>new.id)
    and l.starts_on::timestamp at time zone 'Europe/Istanbul' < slot_end
    and (l.ends_on+1)::timestamp at time zone 'Europe/Istanbul' > slot_start) then
    raise exception 'Schedule overlaps approved leave' using errcode='23P01';
  end if;
  if tg_table_name in ('staff_shifts','staff_leave_requests') and exists(
    select 1 from public.staff_shifts s where s.staff_id=staff and (tg_table_name<>'staff_shifts' or s.id<>new.id)
    and s.starts_at<slot_end and s.ends_at>slot_start) then
    raise exception 'Schedule overlaps an existing shift' using errcode='23P01';
  end if;
  if tg_table_name in ('staff_leave_requests','group_classes','pt_appointments') and exists(
    select 1 from public.group_classes c where c.instructor_id=staff and c.active and (tg_table_name<>'group_classes' or c.id<>new.id)
    and c.starts_at<slot_end and c.ends_at>slot_start) then
    raise exception 'Schedule overlaps an existing class' using errcode='23P01';
  end if;
  if tg_table_name in ('staff_leave_requests','group_classes','pt_appointments') and exists(
    select 1 from public.pt_appointments a where a.pt_id=staff and a.status in ('pending','confirmed') and (tg_table_name<>'pt_appointments' or a.id<>new.id)
    and a.starts_at<slot_end and a.ends_at>slot_start) then
    raise exception 'Schedule overlaps an existing appointment' using errcode='23P01';
  end if;
  return new;
end;
$$;
revoke all on function h2h_audit_private.guard_staff_schedule() from public,anon,authenticated;
do $guard_migration$
begin
  if not exists (select 1 from pg_trigger where tgrelid = 'public.staff_shifts'::regclass and tgname = 'guard_shift_schedule' and not tgisinternal) then
    execute 'create trigger guard_shift_schedule before insert or update of staff_id,starts_at,ends_at on public.staff_shifts for each row execute function h2h_audit_private.guard_staff_schedule()';
  end if;
  if not exists (select 1 from pg_trigger where tgrelid = 'public.staff_leave_requests'::regclass and tgname = 'guard_leave_schedule' and not tgisinternal) then
    execute 'create trigger guard_leave_schedule before insert or update of staff_id,starts_on,ends_on,status on public.staff_leave_requests for each row execute function h2h_audit_private.guard_staff_schedule()';
  end if;
  if not exists (select 1 from pg_trigger where tgrelid = 'public.group_classes'::regclass and tgname = 'guard_class_schedule' and not tgisinternal) then
    execute 'create trigger guard_class_schedule before insert or update of instructor_id,starts_at,ends_at,active on public.group_classes for each row execute function h2h_audit_private.guard_staff_schedule()';
  end if;
  if not exists (select 1 from pg_trigger where tgrelid = 'public.pt_appointments'::regclass and tgname = 'guard_appointment_schedule' and not tgisinternal) then
    execute 'create trigger guard_appointment_schedule before insert or update of pt_id,starts_at,ends_at,status on public.pt_appointments for each row execute function h2h_audit_private.guard_staff_schedule()';
  end if;
end;
$guard_migration$;
commit;
