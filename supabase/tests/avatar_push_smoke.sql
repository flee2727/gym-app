begin;
do $$ begin
 if has_schema_privilege('anon','h2h_push_private','USAGE') or has_schema_privilege('authenticated','h2h_push_private','USAGE')
    or has_function_privilege('anon','h2h_push_private.dispatch(boolean)','EXECUTE')
    or has_function_privilege('authenticated','h2h_push_private.dispatch(boolean)','EXECUTE') then
   raise exception 'Private push scheduler is exposed';
 end if;
 if not exists(select 1 from cron.job where jobname='h2h-push-dispatch' and not active) then
   raise exception 'Push scheduler must remain inactive before device verification';
 end if;
end $$;
do $$ begin
 if not exists(select 1 from storage.buckets where id='profile-avatars' and not public and file_size_limit=262144) then raise exception 'Avatar bucket unsafe'; end if;
 if has_table_privilege('anon','public.profile_photo_shares','select') or has_table_privilege('anon','public.push_devices','select') or has_table_privilege('authenticated','public.push_deliveries','select') or has_function_privilege('authenticated','public.claim_push_deliveries()','execute') then raise exception 'Private delivery boundary violated'; end if;
 if not has_column_privilege('service_role','public.notification_outbox','recipient_id','select') then raise exception 'Delivery reader missing'; end if;
end $$;
insert into auth.users(id,email,raw_user_meta_data) values
 ('c8200000-0000-4000-8000-000000000001','photo-one@example.invalid','{"full_name":"Photo One"}'),
 ('c8200000-0000-4000-8000-000000000002','photo-two@example.invalid','{"full_name":"Photo Two"}');
set local role authenticated;
select set_config('request.jwt.claims','{"sub":"c8200000-0000-4000-8000-000000000001","role":"authenticated"}',true);
insert into public.profile_photo_shares(user_id,share_with_staff) values(auth.uid(),true);
insert into public.push_devices(user_id,token,platform) values(auth.uid(),'synthetic-test-token-only-a','android');
select set_config('request.jwt.claims','{"sub":"c8200000-0000-4000-8000-000000000002","role":"authenticated"}',true);
do $$ begin
 if exists(select 1 from public.profile_photo_shares where user_id='c8200000-0000-4000-8000-000000000001') then raise exception 'Unrelated member viewed sharing record'; end if;
 if exists(select 1 from public.push_devices where token='synthetic-test-token-only-a') then raise exception 'Other member read token'; end if;
 begin
   insert into public.profile_photo_shares(user_id,share_with_staff) values('c8200000-0000-4000-8000-000000000001',false);
   raise exception 'Other member wrote share';
 exception when insufficient_privilege then null; end;
end $$;
reset role;
insert into public.notification_outbox(id,recipient_id,event_type,title,body,dedupe_key) values
 ('c8200000-0000-4000-8000-000000000003','c8200000-0000-4000-8000-000000000001','test','Test','Test','avatar-push-test');
set local role service_role;
do $$ begin
 if not exists(select 1 from public.claim_push_deliveries() where notification_id='c8200000-0000-4000-8000-000000000003' and token='synthetic-test-token-only-a' and attempt=1) then raise exception 'Delivery claim missing'; end if;
 if exists(select 1 from public.claim_push_deliveries() where notification_id='c8200000-0000-4000-8000-000000000003') then raise exception 'Claim lease failed'; end if;
end $$;
rollback;
