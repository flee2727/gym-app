-- Synthetic role tests; no real records are read or modified.
begin;
insert into auth.users(id,email,raw_user_meta_data) values
 ('c8100000-0000-4000-8000-000000000001','calendar-member@example.invalid','{"full_name":"Calendar Member"}'),
 ('c8100000-0000-4000-8000-000000000002','calendar-pt@example.invalid','{"full_name":"Calendar PT"}'),
 ('c8100000-0000-4000-8000-000000000003','calendar-staff@example.invalid','{"full_name":"Calendar Staff"}');
update public.profiles set role='pt' where id='c8100000-0000-4000-8000-000000000002';
update public.profiles set role='dietitian' where id='c8100000-0000-4000-8000-000000000003';
insert into public.pt_appointments(member_id,pt_id,starts_at,ends_at,status)
 values ('c8100000-0000-4000-8000-000000000001','c8100000-0000-4000-8000-000000000002',
 (current_date+1)::timestamp at time zone 'Europe/Istanbul',
 ((current_date+1)::timestamp at time zone 'Europe/Istanbul')+interval '1 hour','confirmed');
set local role authenticated;
select set_config('request.jwt.claims','{"sub":"c8100000-0000-4000-8000-000000000001","role":"authenticated"}',true);
do $$ begin
  begin
    perform public.team_staff_calendar(current_date,current_date+7);
    raise exception 'Member read staff calendar';
  exception when insufficient_privilege then null; end;
  begin
    perform public.staff_plan_pt_appointment('c8100000-0000-4000-8000-000000000001',now()+interval '1 day');
    raise exception 'Member invoked PT scheduling';
  exception when insufficient_privilege then null; end;
end $$;
select set_config('request.jwt.claims','{"sub":"c8100000-0000-4000-8000-000000000003","role":"authenticated"}',true);
do $$ begin
  if not exists(select 1 from public.team_staff_calendar(current_date,current_date+7) where category='Randevu' and staff_name='Calendar PT' and title='Birebir ders') then
    raise exception 'Other staff cannot see anonymized appointment';
  end if;
  if exists(select 1 from public.team_staff_calendar(current_date,current_date+7) where title='Calendar Member') then
    raise exception 'Unrelated staff sees member identity';
  end if;
end $$;
select set_config('request.jwt.claims','{"sub":"c8100000-0000-4000-8000-000000000002","role":"authenticated"}',true);
do $$ begin
  if not exists(select 1 from public.team_staff_calendar(current_date,current_date+7) where title='Calendar Member') then
    raise exception 'Responsible PT cannot see own appointment';
  end if;
  begin
    perform public.staff_plan_pt_appointment('c8100000-0000-4000-8000-000000000001',now()+interval '1 day');
    raise exception 'PT scheduled nonassigned member';
  exception when insufficient_privilege then null; end;
end $$;
rollback;
