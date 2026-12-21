begin;
create table public.weekly_service_plans (
 id uuid primary key default gen_random_uuid(),
 member_id uuid not null references public.profiles(id) on delete cascade,
 created_by uuid not null default auth.uid() references public.profiles(id) on delete cascade,
 creator_role public.app_role not null default public.current_app_role() check (creator_role in ('owner','pt','dietitian')),
 week_start date not null check (extract(isodow from week_start) = 1),
 days text[] not null check (cardinality(days) = 7 and array_position(days, null) is null and days <@ array['','PT görüşmesi','Salon randevusu','Diyetisyen görüşmesi','Takip görüşmesi']::text[] and not(days <@ array['']::text[])),
 times text[] not null check (cardinality(times) = 7 and array_position(times,null) is null and (times[1] = '' or (days[1] <> '' and times[1] ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$')) and (times[2] = '' or (days[2] <> '' and times[2] ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$')) and (times[3] = '' or (days[3] <> '' and times[3] ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$')) and (times[4] = '' or (days[4] <> '' and times[4] ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$')) and (times[5] = '' or (days[5] <> '' and times[5] ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$')) and (times[6] = '' or (days[6] <> '' and times[6] ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$')) and (times[7] = '' or (days[7] <> '' and times[7] ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'))),
 created_at timestamptz not null default now(),
 unique (member_id, created_by, week_start)
);
alter table public.weekly_service_plans enable row level security;
create index weekly_service_plans_member_week_idx on public.weekly_service_plans(member_id, week_start);
revoke all on public.weekly_service_plans from public, anon, authenticated;
grant select on public.weekly_service_plans to authenticated;
grant insert (member_id,week_start,days,times) on public.weekly_service_plans to authenticated;
grant update (days,times) on public.weekly_service_plans to authenticated;
create policy weekly_plan_read on public.weekly_service_plans for select to authenticated
 using ((member_id = (select auth.uid()) and public.current_app_role()='member') or public.is_owner() or (created_by = (select auth.uid()) and creator_role = public.current_app_role() and (public.is_owner() or (public.current_app_role() in ('pt'::public.app_role, 'dietitian'::public.app_role) and public.has_active_assignment(member_id, array[public.current_app_role()])))));
create policy weekly_plan_insert on public.weekly_service_plans for insert to authenticated
 with check ((created_by = (select auth.uid()) and creator_role = public.current_app_role() and (public.is_owner() or (public.current_app_role() in ('pt'::public.app_role, 'dietitian'::public.app_role) and public.has_active_assignment(member_id, array[public.current_app_role()])))) and exists(select 1 from public.profiles p where p.id=member_id and p.role='member'));
create policy weekly_plan_update on public.weekly_service_plans for update to authenticated
 using ((created_by = (select auth.uid()) and creator_role = public.current_app_role() and (public.is_owner() or (public.current_app_role() in ('pt'::public.app_role, 'dietitian'::public.app_role) and public.has_active_assignment(member_id, array[public.current_app_role()])))))
 with check ((created_by = (select auth.uid()) and creator_role = public.current_app_role() and (public.is_owner() or (public.current_app_role() in ('pt'::public.app_role, 'dietitian'::public.app_role) and public.has_active_assignment(member_id, array[public.current_app_role()])))));
commit;