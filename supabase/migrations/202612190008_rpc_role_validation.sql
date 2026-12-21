begin;
CREATE OR REPLACE FUNCTION public.mark_group_class_attendance(target_booking uuid, attendance_status text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare booking_row public.class_bookings%rowtype; class_row public.group_classes%rowtype; actor uuid := (select auth.uid()); actor_role public.app_role := public.current_app_role();
begin
  if actor is null or not coalesce(
    public.is_owner()
    or actor_role = 'reception'::public.app_role
    or actor_role = 'pt'::public.app_role,
    false
  ) then
    raise exception 'Not authorized to manage this class attendance' using errcode='42501';
  end if;
  if attendance_status is null or attendance_status not in ('attended','no_show') then
    raise exception 'Invalid attendance status' using errcode='22023';
  end if;
  select b.* into booking_row from public.class_bookings b where b.id=target_booking for update;
  if not found then raise exception 'Booking not found' using errcode='P0002'; end if;
  select c.* into class_row from public.group_classes c where c.id=booking_row.class_id;
  if not found then raise exception 'Class not found' using errcode='P0002'; end if;
  if not coalesce(
    public.is_owner()
    or actor_role = 'reception'::public.app_role
    or (class_row.instructor_id = actor and actor_role = 'pt'::public.app_role),
    false
  ) then
    raise exception 'Not authorized to manage this class attendance' using errcode='42501';
  end if;
  if booking_row.status<>'booked' then raise exception 'Only active bookings can be marked' using errcode='22023'; end if;
  update public.class_bookings set status=attendance_status where id=target_booking;
  insert into public.audit_log(actor_id,action,resource_type,resource_id,details)
  values(actor,'update','class_attendance',target_booking,
    jsonb_build_object('class_id',booking_row.class_id,'member_id',booking_row.member_id,'status',attendance_status));
  return attendance_status;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.platform_admin_review_owner_application(application_id uuid, decision text, decision_note text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare application_row public.owner_applications%rowtype; target_user_id uuid; clean_note text := nullif(trim(coalesce(decision_note,'')),'');
begin
 if auth.uid() is null or coalesce(auth.jwt() -> 'app_metadata' ->> 'platform_admin','false') <> 'true' then
  raise exception 'Platform administrator access required' using errcode='42501';
 end if;
 if decision is null or decision not in ('approved','rejected') then raise exception 'Invalid review decision' using errcode='22023'; end if;
 if decision='rejected' and clean_note is null then raise exception 'Rejection reason is required' using errcode='22023'; end if;
 perform pg_advisory_xact_lock(hashtextextended('h2hfitness-single-owner-review',0));
 select * into application_row from public.owner_applications where id=application_id and status='pending' for update;
 if not found then raise exception 'Pending application not found or already reviewed' using errcode='P0002'; end if;
 if decision='approved' then
  if exists(select 1 from public.profiles p where p.role='owner'::public.app_role)
  or exists(select 1 from public.owner_applications a where a.status='approved') then
   raise exception 'A salon owner is already configured' using errcode='23505';
  end if;
  select u.id into target_user_id from auth.users u where lower(u.email)=application_row.email and u.email_confirmed_at is not null;
  if target_user_id is null then raise exception 'Applicant must register and verify the same email first' using errcode='22023'; end if;
  update public.profiles set role='owner'::public.app_role,full_name=application_row.applicant_name,updated_at=now()
  where id=target_user_id and role='member'::public.app_role;
  if not found then raise exception 'Verified applicant member profile not found or not eligible' using errcode='22023'; end if;
  update public.gym_settings set gym_name=application_row.gym_name,gym_address=application_row.gym_address,contact_phone=application_row.gym_phone,updated_at=now()
  where id=(select gs.id from public.gym_settings gs order by gs.created_at limit 1);
  if not found then insert into public.gym_settings(gym_name,gym_address,contact_phone) values(application_row.gym_name,application_row.gym_address,application_row.gym_phone); end if;
 end if;
 update public.owner_applications set status=decision,review_note=case when decision='rejected' then clean_note else coalesce(clean_note,'Platform administrator approved') end,reviewed_at=now()
 where id=application_row.id;
end; $function$
;
CREATE OR REPLACE FUNCTION public.pt_check_in()
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid := (select auth.uid()); presence_id uuid;
begin
 if actor is null then raise exception 'Authentication required' using errcode='28000'; end if;
 if public.current_app_role() is distinct from 'pt'::public.app_role then raise exception 'Only PT accounts can mark salon presence' using errcode='42501'; end if;
 insert into public.staff_presence(staff_id) values(actor)
 on conflict (staff_id) where checked_out_at is null do nothing returning id into presence_id;
 if presence_id is null then
   select id into presence_id from public.staff_presence where staff_id=actor and checked_out_at is null order by checked_in_at desc limit 1;
 end if;
 return presence_id;
end; $function$
;
CREATE OR REPLACE FUNCTION public.pt_check_out()
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid := (select auth.uid()); presence_id uuid;
begin
 if actor is null then raise exception 'Authentication required' using errcode='28000'; end if;
 if public.current_app_role() is distinct from 'pt'::public.app_role then raise exception 'Only PT accounts can mark salon presence' using errcode='42501'; end if;
 update public.staff_presence set checked_out_at=now() where staff_id=actor and checked_out_at is null returning id into presence_id;
 if presence_id is null then raise exception 'No open salon presence found'; end if;
 return presence_id;
end; $function$
;
revoke execute on function public.mark_group_class_attendance(uuid, text),
  public.platform_admin_review_owner_application(uuid, text, text),
  public.pt_check_in(), public.pt_check_out() from public, anon;
grant execute on function public.mark_group_class_attendance(uuid, text),
  public.platform_admin_review_owner_application(uuid, text, text),
  public.pt_check_in(), public.pt_check_out() to authenticated;

commit;
