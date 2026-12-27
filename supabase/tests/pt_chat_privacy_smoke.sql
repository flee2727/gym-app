begin;

insert into auth.users (id, email) values
  ('f0000000-0000-4000-8000-000000000001', 'chat-member@example.invalid'),
  ('f0000000-0000-4000-8000-000000000002', 'chat-trainer@example.invalid'),
  ('f0000000-0000-4000-8000-000000000003', 'chat-unassigned@example.invalid'),
  ('f0000000-0000-4000-8000-000000000004', 'chat-owner@example.invalid');
update public.profiles set role = 'pt', phone = '+90 555 000 0000'
where id = 'f0000000-0000-4000-8000-000000000002';
update public.profiles set role = 'owner' where id = 'f0000000-0000-4000-8000-000000000004';
update public.profiles set birth_date = date '1990-01-01' where id = 'f0000000-0000-4000-8000-000000000001';
insert into public.age_verification(user_id, verified_birth_date, verified_by)
values ('f0000000-0000-4000-8000-000000000001', date '1990-01-01', 'f0000000-0000-4000-8000-000000000004');
insert into public.pt_assignments(staff_id, member_id, staff_role) values
  ('f0000000-0000-4000-8000-000000000002', 'f0000000-0000-4000-8000-000000000001', 'pt');
insert into public.staff_availability(staff_id, weekday, starts_at, ends_at) values
  ('f0000000-0000-4000-8000-000000000002', 1, '09:00', '10:00');
insert into public.memberships(member_id, starts_at, ends_at, status) values
  ('f0000000-0000-4000-8000-000000000001', now() - interval '1 day', now() + interval '1 day', 'active'),
  ('f0000000-0000-4000-8000-000000000003', now() - interval '1 day', now() + interval '1 day', 'active');

set local role authenticated;

do $$
declare
  member constant uuid := 'f0000000-0000-4000-8000-000000000001';
  trainer constant uuid := 'f0000000-0000-4000-8000-000000000002';
  stranger constant uuid := 'f0000000-0000-4000-8000-000000000003';
  owner constant uuid := 'f0000000-0000-4000-8000-000000000004';
  message_id uuid;
  outbox_id uuid;
begin
  perform set_config('request.jwt.claim.sub', member::text, true);
  if not exists (select 1 from public.profiles where id = trainer and phone is null)
     or exists (select 1 from public.read_private_pt_phones(array[trainer])) then
    raise exception 'Directory must expose the trainer name and withhold the phone';
  end if;

  message_id := public.send_pt_chat_once(trainer, member, 'Merhaba', repeat('a', 32));
  if public.send_pt_chat_once(trainer, member, 'Merhaba', repeat('a', 32)) <> message_id then
    raise exception 'Retry must return the existing message';
  end if;
  if (select count(*) from public.pt_member_messages where pt_id = trainer and member_id = member) <> 1 then
    raise exception 'Retry duplicated the message';
  end if;

  perform public.accept_member_nutrition_consent();
  insert into public.meals(member_id, meal_type, description) values (member, 'lunch', 'Takip testi');
  insert into public.water_logs(member_id, amount_ml) values (member, 250);

  perform set_config('request.jwt.claim.sub', trainer::text, true);
  if not exists (select 1 from public.meals where member_id = member and description = 'Takip testi')
     or not exists (select 1 from public.water_logs where member_id = member and amount_ml = 250) then
    raise exception 'Assigned trainer cannot read consented nutrition records';
  end if;

  begin
    insert into public.body_metrics(member_id, recorded_by, body_fat_percent, fat_mass_kg)
    values (member, trainer, 22.5, 18);
    raise exception 'Trainer recorded body composition without measurement consent';
  exception when insufficient_privilege then null;
  end;
  perform set_config('request.jwt.claim.sub', member::text, true);
  insert into public.measurement_consent(member_id, allowed) values (member, true);
  perform set_config('request.jwt.claim.sub', trainer::text, true);
  insert into public.body_metrics(member_id, recorded_by, body_fat_percent, fat_mass_kg,
    fat_free_mass_kg, skeletal_muscle_kg, total_body_water_l, measurement_method)
  values (member, trainer, 22.5, 18, 62, 31, 45, 'bia');
  if not exists (
    select 1 from public.body_metrics where member_id = member and recorded_by = trainer
      and body_fat_percent = 22.5 and fat_mass_kg = 18 and measurement_method = 'bia'
  ) then
    raise exception 'Assigned trainer cannot read back the body composition record';
  end if;

  if not exists (select 1 from public.read_private_pt_phones(array[trainer]) where phone = '+90 555 000 0000') then
    raise exception 'Trainer cannot read their private phone';
  end if;
  if not exists (select 1 from public.get_pt_chat_inbox() where member_id = member
                 and unread_count = 1 and last_message = 'Merhaba') then
    raise exception 'Trainer inbox metadata is incorrect';
  end if;
  select id into outbox_id from public.notification_outbox
  where event_type = 'pt_message' and recipient_id = trainer and title = 'Yeni PT mesajı';
  if not exists (select 1 from public.resolve_pt_chat_notification(outbox_id)
                 where pt_id = trainer and member_id = member) then
    raise exception 'Recipient cannot resolve their message notification';
  end if;
  perform public.mark_pt_member_messages_read(trainer, member);
  if not exists (select 1 from public.get_pt_chat_inbox() where member_id = member and unread_count = 0) then
    raise exception 'Read receipt did not clear the unread count';
  end if;
  perform public.send_pt_chat_once(trainer, member, 'Hoş geldin', repeat('c', 32));

  perform set_config('request.jwt.claim.sub', member::text, true);
  -- Both messages share a transaction timestamp in this fixture.
  if not exists (select 1 from public.get_pt_chat_inbox() where pt_id = trainer
                 and unread_count = 1)
     or not exists (select 1 from public.pt_member_messages
                    where sender_id = trainer and message = 'Hoş geldin') then
    raise exception 'Member did not receive the trainer reply';
  end if;

  perform set_config('request.jwt.claim.sub', stranger::text, true);
  if exists (select 1 from public.meals where member_id = member)
     or exists (select 1 from public.water_logs where member_id = member)
     or exists (select 1 from public.body_metrics where member_id = member) then
    raise exception 'Unrelated member can view health or nutrition records';
  end if;

  begin
    perform public.send_pt_chat_once(trainer, stranger, 'Merhaba', repeat('b', 32));
    raise exception 'Unassigned member sent a message';
  exception when insufficient_privilege then null;
  end;
  if exists (select 1 from public.pt_member_messages where pt_id = trainer)
     or exists (select 1 from public.resolve_pt_chat_notification(outbox_id)) then
    raise exception 'Unassigned member could access the thread';
  end if;

  perform set_config('request.jwt.claim.sub', owner::text, true);
  if not exists (select 1 from public.read_private_pt_phones(array[trainer]) where phone = '+90 555 000 0000') then
    raise exception 'Owner lost authorized staff phone access';
  end if;
end;
$$;

reset role;
update public.pt_assignments set starts_on = current_date - 5, ends_on = current_date - 1
where member_id = 'f0000000-0000-4000-8000-000000000001';
set local role authenticated;
select set_config('request.jwt.claim.sub', 'f0000000-0000-4000-8000-000000000001', true);
do $$
begin
  if exists (select 1 from public.get_pt_chat_inbox())
     or exists (select 1 from public.pt_member_messages) then
    raise exception 'Expired assignment can still access the thread';
  end if;
  begin
    perform public.send_pt_member_message('f0000000-0000-4000-8000-000000000002',
      'f0000000-0000-4000-8000-000000000001', 'Expired assignment');
    raise exception 'Legacy send can still use an expired assignment';
  exception when insufficient_privilege then null;
  end;
end;
$$;

rollback;
