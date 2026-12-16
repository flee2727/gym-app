-- Stage 8: secure group-class attendance and instructor visibility.
begin;
drop policy if exists bookings_read_related on public.class_bookings;
create policy bookings_read_related on public.class_bookings for select to authenticated
using (
 member_id = (select auth.uid()) or public.is_owner()
 or public.current_app_role() = 'reception'::public.app_role
 or exists (select 1 from public.group_classes c where c.id = class_bookings.class_id and c.instructor_id = (select auth.uid()))
);

-- Instructors may see only the profile rows of members booked into their own classes.
create policy profiles_select_own_class_roster on public.profiles
for select to authenticated
using (
  exists (
    select 1
    from public.class_bookings b
    join public.group_classes c on c.id = b.class_id
    where b.member_id = profiles.id
      and c.instructor_id = (select auth.uid())
  )
);

create or replace function public.mark_group_class_attendance(target_booking uuid, attendance_status text)
returns text language plpgsql security definer set search_path = ''
as $$
declare booking_row public.class_bookings%rowtype; class_row public.group_classes%rowtype;
begin
 if attendance_status not in ('attended','no_show') then raise exception 'Invalid attendance status'; end if;
 select b.* into booking_row from public.class_bookings b where b.id=target_booking for update;
 if not found then raise exception 'Booking not found'; end if;
 select c.* into class_row from public.group_classes c where c.id=booking_row.class_id;
 if not found then raise exception 'Class not found'; end if;
 if not (public.is_owner() or public.current_app_role()='reception'::public.app_role or class_row.instructor_id=(select auth.uid())) then
  raise exception 'Not authorized to manage this class attendance' using errcode='42501';
 end if;
 if booking_row.status <> 'booked' then raise exception 'Only active bookings can be marked'; end if;
 update public.class_bookings set status=attendance_status where id=target_booking;
 insert into public.audit_log(actor_id,action,resource_type,resource_id,details)
 values ((select auth.uid()),'update','class_attendance',target_booking,
 jsonb_build_object('class_id',booking_row.class_id,'member_id',booking_row.member_id,'status',attendance_status));
 return attendance_status;
end;
$$;
revoke all on function public.mark_group_class_attendance(uuid,text) from public;
grant execute on function public.mark_group_class_attendance(uuid,text) to authenticated;
commit;
