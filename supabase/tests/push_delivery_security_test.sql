-- Disposable database only: all test records are rolled back.
-- Proves that push tokens cannot be hijacked across accounts, that client
-- writes stay behind the RPC boundary, and that dispatch claims are exclusive.
begin;

insert into auth.users(id,email,raw_user_meta_data) values
 ('00000000-0000-4000-8200-000000000001','push-owner@example.invalid','{}'),
 ('00000000-0000-4000-8200-000000000002','push-member-a@example.invalid','{}'),
 ('00000000-0000-4000-8200-000000000003','push-member-b@example.invalid','{}');
update public.profiles set role='owner' where id='00000000-0000-4000-8200-000000000001';

do $$
declare
  member_a uuid := '00000000-0000-4000-8200-000000000002';
  member_b uuid := '00000000-0000-4000-8200-000000000003';
  push_token text := 'fcm-token-aaaaaaaaaaaaaaaaaaaaaaaa';
  device_a text := 'device-aaaaaaaaaaaaaaaa';
  device_b text := 'device-bbbbbbbbbbbbbbbb';
  owner_id uuid;
  claimed integer;
  claimed_again integer;
begin
  if to_regprocedure('public.register_push_device(text,text)') is not null then
    raise exception 'token-only registration overload still exists';
  end if;
  if has_function_privilege('anon','public.register_push_device(text,text,text)','EXECUTE') then
    raise exception 'anonymous push registration is allowed';
  end if;
  if has_table_privilege('authenticated','public.push_devices','INSERT')
     or has_table_privilege('authenticated','public.push_devices','UPDATE')
     or has_table_privilege('authenticated','public.push_devices','DELETE') then
    raise exception 'direct push_devices writes are allowed';
  end if;

  -- Member A registers the installation.
  perform set_config('request.jwt.claim.sub', member_a::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', member_a::text, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.role', 'authenticated', true);
  set local role authenticated;
  perform public.register_push_device(push_token, 'android', device_a);
  reset role;

  select user_id into owner_id from public.push_devices where token = push_token;
  if owner_id is distinct from member_a then
    raise exception 'first registration did not bind the token to member A';
  end if;

  -- Member B knows the token but not the installation id: takeover is refused.
  perform set_config('request.jwt.claim.sub', member_b::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', member_b::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  begin
    perform public.register_push_device(push_token, 'android', device_b);
    raise exception 'member B hijacked member A push token';
  exception when insufficient_privilege then
    null;
  end;
  reset role;

  select user_id into owner_id from public.push_devices where token = push_token;
  if owner_id is distinct from member_a then
    raise exception 'refused takeover still changed token ownership';
  end if;

  -- Same installation switching accounts is allowed and removes the old binding.
  perform set_config('request.jwt.claim.sub', member_b::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', member_b::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  perform public.register_push_device(push_token, 'ios', device_a);
  reset role;
  select user_id into owner_id from public.push_devices where token = push_token;
  if owner_id is distinct from member_b then
    raise exception 'same-installation account switch did not rebind the token';
  end if;
  if (select count(*) from public.push_devices where device_id = device_a) <> 1 then
    raise exception 'same installation kept duplicate device rows';
  end if;

  -- Validation and authenticated-only boundaries.
  perform set_config('request.jwt.claim.sub', member_a::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', member_a::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  begin
    perform public.register_push_device('short', 'android', device_a);
    raise exception 'short token accepted';
  exception when invalid_parameter_value then
    null;
  end;
  begin
    perform public.register_push_device(repeat('t', 40), 'windows', device_a);
    raise exception 'invalid platform accepted';
  exception when invalid_parameter_value then
    null;
  end;
  begin
    perform public.register_push_device(repeat('t', 40), 'android', 'short');
    raise exception 'short device id accepted';
  exception when invalid_parameter_value then
    null;
  end;
  reset role;

  -- Client cannot read another account's device rows.
  set local role authenticated;
  if (select count(*) from public.push_devices) <> 0 then
    raise exception 'member sees device rows from another account';
  end if;
  reset role;

  -- Dispatch claims are exclusive and service-role only.
  if has_function_privilege('authenticated','public.claim_due_notifications(integer)','EXECUTE') then
    raise exception 'authenticated can claim notifications';
  end if;
  insert into public.notification_outbox(recipient_id,event_type,title,body,dedupe_key)
  values (member_a,'test','Test','Body','push-test-1'),
         (member_b,'test','Test','Body','push-test-2');

  perform set_config('request.jwt.claim.role','service_role',true);
  perform set_config('request.jwt.claims', json_build_object('role', 'service_role')::text, true);
  set local role service_role;
  select count(*) into claimed from public.claim_due_notifications(10);
  select count(*) into claimed_again from public.claim_due_notifications(10);
  reset role;
  if claimed <> 2 then
    raise exception 'expected 2 claimed rows, got %', claimed;
  end if;
  if claimed_again <> 0 then
    raise exception 'overlapping dispatch claimed the same rows twice';
  end if;
  if exists (
    select 1 from public.notification_outbox
    where dedupe_key like 'push-test-%' and (claimed_at is null or dispatch_attempts <> 1)
  ) then
    raise exception 'claimed rows were not stamped';
  end if;

  -- Exhausted rows are never claimed again.
  update public.notification_outbox set dispatch_attempts = 8, claimed_at = null
  where dedupe_key = 'push-test-1';
  update public.notification_outbox set claimed_at = null
  where dedupe_key = 'push-test-2';
  perform set_config('request.jwt.claim.role','service_role',true);
  perform set_config('request.jwt.claims', json_build_object('role', 'service_role')::text, true);
  set local role service_role;
  select count(*) into claimed from public.claim_due_notifications(10);
  reset role;
  if claimed <> 1 then
    raise exception 'exhausted row was claimed again';
  end if;
end $$;

rollback;
