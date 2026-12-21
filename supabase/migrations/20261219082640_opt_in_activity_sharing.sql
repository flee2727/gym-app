begin;
create table public.activity_share_preferences (
  member_id uuid primary key references public.profiles(id) on delete cascade,
  share_steps boolean not null default false,
  updated_at timestamptz not null default clock_timestamp()
);
create table public.shared_daily_activity (
  member_id uuid not null references public.profiles(id) on delete cascade,
  activity_date date not null,
  steps integer not null check(steps between 0 and 200000),
  shared_at timestamptz not null default clock_timestamp(),
  primary key(member_id,activity_date)
);
alter table public.activity_share_preferences enable row level security;
alter table public.shared_daily_activity enable row level security;
revoke all on public.activity_share_preferences,public.shared_daily_activity from public,anon,authenticated;
grant select on public.activity_share_preferences,public.shared_daily_activity to authenticated;
grant insert(member_id,share_steps),update(member_id,share_steps) on public.activity_share_preferences to authenticated;
grant insert(member_id,activity_date,steps),update(member_id,activity_date,steps) on public.shared_daily_activity to authenticated;
create function public.touch_activity_preference()
returns trigger language plpgsql security invoker set search_path='' as $$
begin new.updated_at:=clock_timestamp(); return new; end;
$$;
revoke all on function public.touch_activity_preference() from public,anon,authenticated;
create trigger activity_share_updated before update on public.activity_share_preferences for each row execute function public.touch_activity_preference();

create policy activity_preference_read on public.activity_share_preferences for select to authenticated using (
  member_id=(select auth.uid()) or (share_steps and (
    public.is_owner() or (public.current_app_role() in ('pt','dietitian') and public.has_active_assignment(member_id,array['pt','dietitian']::public.app_role[]))
  ))
);
create policy activity_pref_insert on public.activity_share_preferences for insert to authenticated with check (
  member_id=(select auth.uid()) and public.current_app_role()='member'
);
create policy activity_pref_update on public.activity_share_preferences for update to authenticated
using(member_id=(select auth.uid()) and public.current_app_role()='member')
with check(member_id=(select auth.uid()) and public.current_app_role()='member');

create policy activity_read on public.shared_daily_activity for select to authenticated using (
  member_id=(select auth.uid()) or exists(select 1 from public.activity_share_preferences p
    where p.member_id=shared_daily_activity.member_id and p.share_steps and shared_daily_activity.shared_at>=p.updated_at)
);
create policy activity_insert on public.shared_daily_activity for insert to authenticated with check (
  member_id=(select auth.uid()) and public.current_app_role()='member'
  and activity_date=(now() at time zone 'Europe/Istanbul')::date
  and exists(select 1 from public.activity_share_preferences p where p.member_id=shared_daily_activity.member_id and p.share_steps)
);
create policy activity_update on public.shared_daily_activity for update to authenticated
using(member_id=(select auth.uid()) and activity_date=(now() at time zone 'Europe/Istanbul')::date)
with check(member_id=(select auth.uid()) and public.current_app_role()='member'
  and activity_date=(now() at time zone 'Europe/Istanbul')::date
  and exists(select 1 from public.activity_share_preferences p where p.member_id=shared_daily_activity.member_id and p.share_steps));

create function public.touch_activity_sharing()
returns trigger language plpgsql security invoker set search_path='' as $$
begin new.shared_at:=clock_timestamp(); return new; end;
$$;
revoke all on function public.touch_activity_sharing() from public,anon,authenticated;
create trigger shared_activity_timestamp before update on public.shared_daily_activity for each row execute function public.touch_activity_sharing();
commit;
