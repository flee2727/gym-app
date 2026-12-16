-- Stage 11: operational reporting, availability-validated PT requests and notification outbox.
begin;

-- Prevent a new membership from terminating a non-overlapping future membership.
create or replace function public.owner_assign_membership(target_member uuid,target_package uuid,starts_on timestamptz)
returns uuid language plpgsql security definer set search_path=''
as $$
declare package_row public.membership_packages%rowtype; new_id uuid; new_end timestamptz;
begin
 if (select auth.uid()) is null or not public.is_owner() then raise exception 'Owner role required' using errcode='42501'; end if;
 if starts_on is null then raise exception 'Membership start date is required'; end if;
 perform pg_advisory_xact_lock(hashtextextended('membership:'||target_member::text,0));
 perform 1 from public.profiles where id=target_member and role='member'::public.app_role for update;
 if not found then raise exception 'Member not found'; end if;
 select * into package_row from public.membership_packages where id=target_package and active for share;
 if not found then raise exception 'Active package not found'; end if;
 new_end := starts_on + make_interval(days=>package_row.duration_days);
 update public.memberships
    set status='ended'::public.membership_status
  where member_id=target_member
    and status='active'::public.membership_status
    and starts_at < new_end
    and ends_at > starts_on;
 insert into public.memberships(member_id,package_id,starts_at,ends_at,status)
 values(target_member,target_package,starts_on,new_end,'active'::public.membership_status)
 returning id into new_id;
 insert into public.audit_log(actor_id,action,resource_type,resource_id,details)
 values((select auth.uid()),'create','membership',new_id,
        jsonb_build_object('member_id',target_member,'package_id',target_package,'starts_at',starts_on,'ends_at',new_end));
 return new_id;
end; $$;

-- Resepsiyon günlük giriş/çıkış raporu. Yalnızca toplu sayılar döndürür.
create or replace function public.get_reception_daily_report(report_day date default current_date)
returns table(checkins_count bigint, checkouts_count bigint, unique_members bigint, currently_inside bigint)
language plpgsql stable security definer set search_path=''
as $$
begin
 if not (public.is_owner() or public.current_app_role()='reception'::public.app_role) then
  raise exception 'Reception or owner role required' using errcode='42501';
 end if;
 return query
 select count(*) filter(where c.checked_in_at >= report_day::timestamptz and c.checked_in_at < (report_day+1)::timestamptz),
        count(*) filter(where c.checked_out_at >= report_day::timestamptz and c.checked_out_at < (report_day+1)::timestamptz),
        count(distinct c.member_id) filter(where c.checked_in_at >= report_day::timestamptz and c.checked_in_at < (report_day+1)::timestamptz),
        (select count(*) from public.checkins x where x.checked_out_at is null)
 from public.checkins c;
end; $$;
revoke all on function public.get_reception_daily_report(date) from public;
grant execute on function public.get_reception_daily_report(date) to authenticated;

-- Group class summary for owner/reception, without exposing unrelated member records.
create or replace function public.get_group_attendance_report(from_day date,to_day date)
returns table(class_id uuid,class_title text,starts_at timestamptz,capacity integer,booked_count bigint,attended_count bigint,no_show_count bigint,cancelled_count bigint)
language plpgsql stable security definer set search_path=''
as $$
begin
 if not (public.is_owner() or public.current_app_role()='reception'::public.app_role) then
  raise exception 'Reception or owner role required' using errcode='42501';
 end if;
 if to_day < from_day or to_day-from_day > 366 then raise exception 'Invalid date range'; end if;
 return query
 select c.id,c.title,c.starts_at,c.capacity,
        count(b.id) filter(where b.status='booked'),
        count(b.id) filter(where b.status='attended'),
        count(b.id) filter(where b.status='no_show'),
        count(b.id) filter(where b.status='cancelled')
 from public.group_classes c
 left join public.class_bookings b on b.class_id=c.id
 where c.starts_at >= from_day::timestamptz and c.starts_at < (to_day+1)::timestamptz
 group by c.id,c.title,c.starts_at,c.capacity
 order by c.starts_at desc;
end; $$;
revoke all on function public.get_group_attendance_report(date,date) from public;
grant execute on function public.get_group_attendance_report(date,date) to authenticated;

-- PT requests must fit within the PT's explicitly published public availability.
create or replace function public.member_request_pt_appointment(target_pt uuid,appointment_start timestamptz,member_message text default null)
returns uuid language plpgsql security definer set search_path=''
as $$
declare new_id uuid; appointment_end timestamptz; local_start timestamp; local_end timestamp; day_number integer;
begin
 if public.current_app_role() <> 'member'::public.app_role then raise exception 'Member role required' using errcode='42501'; end if;
 if appointment_start <= now() or appointment_start > now()+interval '90 days' then raise exception 'Appointment date is outside the allowed range'; end if;
 if not exists(select 1 from public.pt_assignments a where a.staff_id=target_pt and a.member_id=(select auth.uid()) and a.staff_role='pt'::public.app_role and a.active) then
  raise exception 'This PT is not assigned to the member' using errcode='42501';
 end if;
 appointment_end := appointment_start + interval '60 minutes';
 if not exists(select 1 from public.memberships m where m.member_id=(select auth.uid()) and m.status='active'::public.membership_status and m.starts_at <= appointment_start and m.ends_at >= appointment_end) then
  raise exception 'An active membership covering the appointment is required';
 end if;
 local_start := appointment_start at time zone 'Europe/Istanbul';
 local_end := appointment_end at time zone 'Europe/Istanbul';
 if local_end::date <> local_start::date then raise exception 'Appointment cannot cross midnight'; end if;
 day_number := extract(isodow from local_start)::integer;
 if not exists(
  select 1 from public.staff_availability a
  where a.staff_id=target_pt and a.active and a.weekday=day_number
    and local_start::time >= a.starts_at
    and local_end::time <= a.ends_at
 ) then raise exception 'Selected time is outside published PT availability'; end if;
 if exists(select 1 from public.pt_appointments p where (p.pt_id=target_pt or p.member_id=(select auth.uid())) and p.status in ('pending','confirmed') and p.starts_at < appointment_end and p.ends_at > appointment_start) then
  raise exception 'PT already has an appointment at this time';
 end if;
 insert into public.pt_appointments(member_id,pt_id,starts_at,ends_at,status,member_note)
 values((select auth.uid()),target_pt,appointment_start,appointment_end,'pending',nullif(trim(member_message),''))
 returning id into new_id;
 return new_id;
end; $$;
revoke all on function public.member_request_pt_appointment(uuid,timestamptz,text) from public;
grant execute on function public.member_request_pt_appointment(uuid,timestamptz,text) to authenticated;
revoke insert on public.pt_appointments from authenticated;

-- Notification outbox: trusted DB triggers enqueue events; a server-side worker
-- can deliver them through FCM without putting service credentials in Flutter.
create table public.notification_outbox(
 id uuid primary key default gen_random_uuid(),
 recipient_id uuid not null references public.profiles(id) on delete cascade,
 event_type text not null,
 title text not null,
 body text not null,
 dedupe_key text not null unique,
 scheduled_at timestamptz not null default now(),
 sent_at timestamptz,
 created_at timestamptz not null default now()
);
create index notification_outbox_pending_idx on public.notification_outbox(scheduled_at) where sent_at is null;
alter table public.notification_outbox enable row level security;
create policy notification_outbox_recipient_read on public.notification_outbox
 for select to authenticated using(recipient_id=(select auth.uid()));
-- No client insert/update/delete policy: only trusted triggers and service role may write.

create or replace function public.enqueue_membership_reminders()
returns integer language plpgsql security definer set search_path=''
as $$
declare inserted_count integer;
begin
 insert into public.notification_outbox(recipient_id,event_type,title,body,dedupe_key,scheduled_at)
 select m.member_id,'membership_expiry','Üyelik hatırlatması',
        case when m.ends_at <= now()+interval '1 day' then 'Üyeliğinin bitmesine yaklaşık 1 gün kaldı.'
             else 'Üyeliğinin bitmesine 7 gün kaldı.' end,
        'membership:'||m.id::text||':'||case when m.ends_at <= now()+interval '1 day' then '1d' else '7d' end,
        now()
 from public.memberships m
 where m.status='active'::public.membership_status
   and ((m.ends_at > now()+interval '23 hours' and m.ends_at <= now()+interval '25 hours')
     or (m.ends_at > now()+interval '6 days 23 hours' and m.ends_at <= now()+interval '7 days 1 hour'))
 on conflict(dedupe_key) do nothing;
 get diagnostics inserted_count = row_count;
 return inserted_count;
end; $$;
revoke all on function public.enqueue_membership_reminders() from public;
grant execute on function public.enqueue_membership_reminders() to service_role;

create or replace function public.enqueue_booking_notification()
returns trigger language plpgsql security definer set search_path=''
as $$
declare class_title text; class_time timestamptz;
begin
 select c.title,c.starts_at into class_title,class_time from public.group_classes c where c.id=new.class_id;
 if tg_op='INSERT' and new.status='booked' then
  insert into public.notification_outbox(recipient_id,event_type,title,body,dedupe_key)
  values(new.member_id,'class_booking','Grup dersi rezervasyonu',class_title||' rezervasyonun oluşturuldu.',
         'class-booking:'||new.id::text) on conflict(dedupe_key) do nothing;
 end if;
 if tg_op='UPDATE' and new.status in ('attended','no_show') and old.status is distinct from new.status then
  insert into public.notification_outbox(recipient_id,event_type,title,body,dedupe_key)
  values(new.member_id,'class_attendance','Grup dersi katılımı',class_title||' için katılım durumun güncellendi.',
         'class-attendance:'||new.id::text||':'||new.status) on conflict(dedupe_key) do nothing;
 end if;
 return new;
end; $$;
create trigger class_booking_notification after insert or update of status on public.class_bookings
for each row execute function public.enqueue_booking_notification();

create or replace function public.enqueue_appointment_notification()
returns trigger language plpgsql security definer set search_path=''
as $$
declare recipient uuid; member_name text;
begin
 if tg_op='INSERT' then
  insert into public.notification_outbox(recipient_id,event_type,title,body,dedupe_key)
  values(new.pt_id,'pt_appointment_request','Yeni PT randevu talebi','Bir üye senden birebir randevu istedi.',
         'pt-request:'||new.id::text) on conflict(dedupe_key) do nothing;
 elsif new.status is distinct from old.status then
  recipient := new.member_id;
  insert into public.notification_outbox(recipient_id,event_type,title,body,dedupe_key)
  values(recipient,'pt_appointment_status','PT randevu durumu','PT randevu talebinin durumu: '||new.status,
         'pt-status:'||new.id::text||':'||new.status) on conflict(dedupe_key) do nothing;
 end if;
 return new;
end; $$;
create trigger pt_appointment_notification after insert or update of status on public.pt_appointments
for each row execute function public.enqueue_appointment_notification();

commit;
