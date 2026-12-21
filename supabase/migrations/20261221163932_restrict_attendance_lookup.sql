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
