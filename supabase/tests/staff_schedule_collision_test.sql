-- Isolated CI database: fixtures are rolled back after the checks.
begin;
insert into auth.users(id,email,raw_user_meta_data) values
 ('00000000-0000-4000-8200-000000000001','schedule-owner@example.invalid','{}'),
 ('00000000-0000-4000-8200-000000000002','schedule-trainer@example.invalid','{}'),
 ('00000000-0000-4000-8200-000000000003','schedule-member@example.invalid','{}');
update public.profiles set role='owner' where id='00000000-0000-4000-8200-000000000001';
update public.profiles set role='pt' where id='00000000-0000-4000-8200-000000000002';
do $$
declare
  owner_id uuid := '00000000-0000-4000-8200-000000000001';
  trainer_id uuid := '00000000-0000-4000-8200-000000000002';
  member_id uuid := '00000000-0000-4000-8200-000000000003';
  start_time timestamptz := date_trunc('day',now()+interval '14 days')+interval '10 hours';
begin
  insert into public.staff_shifts(staff_id,created_by,starts_at,ends_at)
  values(trainer_id,owner_id,start_time,start_time+interval '4 hours');
  begin
    insert into public.staff_shifts(staff_id,created_by,starts_at,ends_at)
    values(trainer_id,owner_id,start_time+interval '1 hour',start_time+interval '2 hours');
    raise exception 'overlapping shift was accepted';
  exception when exclusion_violation then null; end;
  -- A class may be scheduled within a shift.
  insert into public.group_classes(title,instructor_id,starts_at,ends_at,capacity)
  values('Schedule test',trainer_id,start_time+interval '1 hour',start_time+interval '2 hours',10);
  begin
    insert into public.pt_appointments(member_id,pt_id,starts_at,ends_at,status)
    values(member_id,trainer_id,start_time+interval '90 minutes',start_time+interval '150 minutes','confirmed');
    raise exception 'class and PT appointment overlap was accepted';
  exception when exclusion_violation then null; end;
  -- Back-to-back appointments are not overlapping.
  insert into public.pt_appointments(member_id,pt_id,starts_at,ends_at,status)
  values(member_id,trainer_id,start_time+interval '2 hours',start_time+interval '3 hours','confirmed');
  begin
    insert into public.staff_leave_requests(staff_id,starts_on,ends_on,status)
    values(trainer_id,(start_time at time zone 'Europe/Istanbul')::date,
      (start_time at time zone 'Europe/Istanbul')::date,'approved');
    raise exception 'leave overlapping work was accepted';
  exception when exclusion_violation then null; end;
end $$;
rollback;
