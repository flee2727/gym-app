begin;
-- Private, optional profile picture sharing. No public URLs or broad member access.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('profile-avatars','profile-avatars',false,262144,array['image/jpeg'])
on conflict(id) do nothing;
create table public.profile_photo_shares (
 user_id uuid primary key references public.profiles(id) on delete cascade,
 share_with_staff boolean not null default false
);
alter table public.profile_photo_shares enable row level security;
revoke all on public.profile_photo_shares from public,anon,authenticated;
grant select,insert,update on public.profile_photo_shares to authenticated;
create policy photo_share_read on public.profile_photo_shares for select to authenticated using (
 user_id=(select auth.uid()) or (
 share_with_staff and (public.is_owner() or public.current_app_role()='reception' or
 (public.current_app_role() in ('pt','dietitian') and public.has_active_assignment(user_id)))
 ));
create policy photo_share_insert on public.profile_photo_shares for insert to authenticated with check(user_id=(select auth.uid()));
create policy photo_share_update on public.profile_photo_shares for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
create policy avatar_read on storage.objects for select to authenticated using (
 bucket_id='profile-avatars' and (
 name=(select auth.uid())::text||'/avatar.jpg' or
 exists(select 1 from public.profile_photo_shares s where s.share_with_staff and name=s.user_id::text||'/avatar.jpg')
 ));
create policy avatar_insert on storage.objects for insert to authenticated with check(bucket_id='profile-avatars' and name=(select auth.uid())::text||'/avatar.jpg');
create policy avatar_update on storage.objects for update to authenticated using(bucket_id='profile-avatars' and name=(select auth.uid())::text||'/avatar.jpg') with check(bucket_id='profile-avatars' and name=(select auth.uid())::text||'/avatar.jpg');
create policy avatar_delete on storage.objects for delete to authenticated using(bucket_id='profile-avatars' and name=(select auth.uid())::text||'/avatar.jpg');

-- Device registrations are private; the sender service, never the client, reads other accounts.
create table public.push_devices (
 user_id uuid not null references public.profiles(id) on delete cascade,
 token text primary key check(length(token) between 20 and 4096),
 platform text not null check(platform in ('android','ios')),
 updated_at timestamptz not null default now()
);
create index push_devices_user_idx on public.push_devices(user_id);
alter table public.push_devices enable row level security;
revoke all on public.push_devices from public,anon,authenticated;
grant select,insert,update,delete on public.push_devices to authenticated;
grant all on public.push_devices to service_role;
create policy push_device_self_select on public.push_devices for select to authenticated using(user_id=(select auth.uid()));
create policy push_device_self_insert on public.push_devices for insert to authenticated with check(user_id=(select auth.uid()));
create policy push_device_self_update on public.push_devices for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
create policy push_device_self_delete on public.push_devices for delete to authenticated using(user_id=(select auth.uid()));
create table public.push_deliveries (
 notification_id uuid not null references public.notification_outbox(id) on delete cascade,
 token text not null references public.push_devices(token) on delete cascade,
 attempts int not null default 0,
 next_try timestamptz not null default now(),
 delivered_at timestamptz,
 primary key(notification_id,token)
);
alter table public.push_deliveries enable row level security;
revoke all on public.push_deliveries from public,anon,authenticated;
grant all on public.push_deliveries to service_role;
-- Claim in a transaction with leases; never give clients the device token list.
create function public.claim_push_deliveries()
returns table(notification_id uuid, token text, attempt int)
language plpgsql security invoker set search_path=''
as $$
begin
 insert into public.push_deliveries(notification_id,token)
 select n.id,d.token from public.notification_outbox n join public.push_devices d on d.user_id=n.recipient_id
 where n.scheduled_at<=now() and n.scheduled_at>=now()-interval '1 day'
 and n.created_at >= d.updated_at - interval '1 day' and d.updated_at>=now()-interval '30 days'
 and n.read_at is null on conflict do nothing;
 return query with pending as (
 select p.notification_id,p.token from public.push_deliveries p
 join public.notification_outbox n on n.id=p.notification_id
 join public.push_devices d on d.token=p.token and d.user_id=n.recipient_id
 where p.delivered_at is null and p.attempts<3 and p.next_try<=now()
 and n.read_at is null and n.scheduled_at>=now()-interval '1 day'
 and d.updated_at>=now()-interval '30 days'
 order by p.next_try limit 50 for update of p skip locked
 ) update public.push_deliveries d set attempts=d.attempts+1,next_try=now()+interval '5 minutes'
 from pending p where d.notification_id=p.notification_id and d.token=p.token
 returning d.notification_id,d.token,d.attempts;
end $$;
revoke all on function public.claim_push_deliveries() from public,anon,authenticated;
grant execute on function public.claim_push_deliveries() to service_role;
commit;
