-- Disposable database only: all test records are rolled back.
begin;
insert into auth.users(id,email,raw_user_meta_data) values
 ('00000000-0000-4000-8100-000000000001','pt-private-owner@example.invalid','{}'),
 ('00000000-0000-4000-8100-000000000002','pt-private-staff@example.invalid','{}'),
 ('00000000-0000-4000-8100-000000000003','pt-private-member@example.invalid','{}'),
 ('00000000-0000-4000-8100-000000000004','pt-private-other@example.invalid','{}'),
 ('00000000-0000-4000-8100-000000000005','pt-private-unassigned@example.invalid','{}');
update public.profiles set role='owner' where id='00000000-0000-4000-8100-000000000001';
update public.profiles set role='pt' where id='00000000-0000-4000-8100-000000000002';
update public.profiles set role='pt' where id='00000000-0000-4000-8100-000000000005';
insert into public.pt_assignments(staff_id,member_id,staff_role,active)
values('00000000-0000-4000-8100-000000000002','00000000-0000-4000-8100-000000000003','pt',true);
do $$
declare member_id uuid := '00000000-0000-4000-8100-000000000003';
begin
  if has_function_privilege('anon','public.member_has_active_pt(uuid)','execute') then
    raise exception 'anonymous execution is allowed';
  end if;
  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8100-000000000003',true);
  perform set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-4000-8100-000000000003', 'role', 'authenticated')::text, true);
  if public.member_has_active_pt(member_id) is distinct from true then raise exception 'member cannot read own PT status'; end if;
  begin
    perform public.mark_group_class_attendance('00000000-0000-4000-8100-999999999999','attended');
    raise exception 'member could attempt attendance lookup';
  exception when insufficient_privilege then
    null;
  end;
  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8100-000000000004',true);
  perform set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-4000-8100-000000000004', 'role', 'authenticated')::text, true);
  if public.member_has_active_pt(member_id) is distinct from false then raise exception 'unrelated member can read PT status'; end if;
  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8100-000000000005',true);
  perform set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-4000-8100-000000000005', 'role', 'authenticated')::text, true);
  if public.member_has_active_pt(member_id) is distinct from false then raise exception 'unassigned PT can read PT status'; end if;
  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8100-000000000002',true);
  perform set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-4000-8100-000000000002', 'role', 'authenticated')::text, true);
  if public.member_has_active_pt(member_id) is distinct from true then raise exception 'assigned PT cannot read client status'; end if;
  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8100-000000000001',true);
  perform set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-4000-8100-000000000001', 'role', 'authenticated')::text, true);
  if public.member_has_active_pt(member_id) is distinct from true then raise exception 'owner cannot read client status'; end if;
  if public.member_has_active_pt(null) is distinct from false then raise exception 'null target accepted'; end if;
  update public.pt_assignments set active=false where staff_id='00000000-0000-4000-8100-000000000002';
  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8100-000000000003',true);
  perform set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-4000-8100-000000000003', 'role', 'authenticated')::text, true);
  if public.member_has_active_pt(member_id) is distinct from false then raise exception 'inactive assignment reported as active'; end if;
end $$;
rollback;
