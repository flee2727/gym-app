-- Runs only on the disposable CI database; all fixtures roll back.
begin;
insert into auth.users(id,email,raw_user_meta_data) values
 ('00000000-0000-4000-8000-000000000001','league-owner@example.invalid','{}'),
 ('00000000-0000-4000-8000-000000000002','league-a@example.invalid','{}'),
 ('00000000-0000-4000-8000-000000000003','league-b@example.invalid','{}'),
 ('00000000-0000-4000-8000-000000000004','league-minor@example.invalid','{}'),
 ('00000000-0000-4000-8000-000000000005','league-private@example.invalid','{}');
update public.profiles set role='owner' where id='00000000-0000-4000-8000-000000000001';
update public.profiles set birth_date='1990-01-01' where id in ('00000000-0000-4000-8000-000000000002','00000000-0000-4000-8000-000000000003','00000000-0000-4000-8000-000000000005');
update public.profiles set birth_date=(current_date-interval '15 years')::date where id='00000000-0000-4000-8000-000000000004';
insert into public.age_verification(user_id,verified_birth_date,verified_by)
select id,birth_date,'00000000-0000-4000-8000-000000000001' from public.profiles where id in
 ('00000000-0000-4000-8000-000000000002','00000000-0000-4000-8000-000000000003','00000000-0000-4000-8000-000000000004','00000000-0000-4000-8000-000000000005');
insert into public.member_leaderboard_settings(member_id,display_name,show_strength) values
 ('00000000-0000-4000-8000-000000000002','Adult A',true),
 ('00000000-0000-4000-8000-000000000003','Adult B',true),
 ('00000000-0000-4000-8000-000000000004','Minor',true),
 ('00000000-0000-4000-8000-000000000005','Private',false);
insert into public.workout_logs(member_id,exercise_id,set_number,reps,weight)
select id,(select id from public.exercises order by name limit 1),1,5,
 case when id='00000000-0000-4000-8000-000000000002' then 50
      when id='00000000-0000-4000-8000-000000000003' then 40 else 99 end
from public.profiles where id in ('00000000-0000-4000-8000-000000000002','00000000-0000-4000-8000-000000000003','00000000-0000-4000-8000-000000000004','00000000-0000-4000-8000-000000000005');
do $$
declare ex uuid; n integer; denied boolean;
begin
 select id into ex from public.exercises order by name limit 1;
 if ex is null then raise exception 'exercise fixture unavailable'; end if;
 if has_function_privilege('anon','public.get_member_strength_leaderboard(uuid,integer)','EXECUTE') then raise exception 'anonymous leaderboard access'; end if;
 perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000002',true);
 perform set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-4000-8000-000000000002', 'role', 'authenticated')::text, true);
 select count(*) into n from public.get_member_strength_leaderboard(ex,30);
 if n<>2 then raise exception 'expected two opted-in adults, got %',n; end if;
 perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
 perform set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-4000-8000-000000000001', 'role', 'authenticated')::text, true);
 select count(*) into n from public.owner_strength_leaderboard(ex,30);
 if n<>2 then raise exception 'owner league must include only two opted-in adults, got %',n; end if;
 select count(*) into n from public.owner_strength_leaderboard(ex,30) where full_name not in ('Adult A','Adult B');
 if n<>0 then raise exception 'owner league exposed an unselected name'; end if;
 update public.member_leaderboard_settings set show_strength=false where member_id='00000000-0000-4000-8000-000000000003';
 select count(*) into n from public.owner_strength_leaderboard(ex,30);
 if n<>1 then raise exception 'withdrawn participant still visible to owner'; end if;
 perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000002',true);
 perform set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-4000-8000-000000000002', 'role', 'authenticated')::text, true);
 select count(*) into n from public.get_member_strength_leaderboard(ex,30);
 if n<>1 then raise exception 'withdrawn participant still visible'; end if;
 perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000004',true);
 perform set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-4000-8000-000000000004', 'role', 'authenticated')::text, true);
 denied:=false;
 begin perform * from public.get_member_strength_leaderboard(ex,30); exception when insufficient_privilege then denied:=true; end;
 if not denied then raise exception 'minor viewer was not denied'; end if;
 perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000005',true);
 perform set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-4000-8000-000000000005', 'role', 'authenticated')::text, true);
 denied:=false;
 begin perform * from public.get_member_strength_leaderboard(ex,30); exception when insufficient_privilege then denied:=true; end;
 if not denied then raise exception 'non-participant viewer was not denied'; end if;
end $$;
rollback;
