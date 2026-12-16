-- Stage 9: owner-only staff shifts/leave; separate staff availability visible to members.
begin;
create table public.staff_shifts (
 id uuid primary key default gen_random_uuid(),
 staff_id uuid not null references public.profiles(id) on delete cascade,
 starts_at timestamptz not null,
 ends_at timestamptz not null,
 shift_note text,
 created_by uuid not null references public.profiles(id),
 created_at timestamptz not null default now(),
 check (ends_at > starts_at)
);
create index staff_shifts_staff_time_idx on public.staff_shifts(staff_id,starts_at);
create table public.staff_leave_requests (
 id uuid primary key default gen_random_uuid(),
 staff_id uuid not null references public.profiles(id) on delete cascade,
 starts_on date not null,
 ends_on date not null,
 reason text,
 status text not null default 'pending' check(status in ('pending','approved','rejected')),
 reviewed_by uuid references public.profiles(id),
 reviewed_at timestamptz,
 created_at timestamptz not null default now(),
 check(ends_on >= starts_on)
);
create index staff_leave_staff_idx on public.staff_leave_requests(staff_id,starts_on desc);
create table public.staff_availability (
 id uuid primary key default gen_random_uuid(),
 staff_id uuid not null references public.profiles(id) on delete cascade,
 weekday smallint not null check(weekday between 1 and 7),
 starts_at time not null,
 ends_at time not null,
 active boolean not null default true,
 public_note text,
 updated_at timestamptz not null default now(),
 unique(staff_id,weekday,starts_at),
 check(ends_at > starts_at)
);
alter table public.staff_shifts enable row level security;
alter table public.staff_leave_requests enable row level security;
alter table public.staff_availability enable row level security;
create policy staff_shifts_owner_only on public.staff_shifts for all to authenticated using(public.is_owner()) with check(public.is_owner());
create policy staff_leave_owner_only on public.staff_leave_requests for all to authenticated using(public.is_owner()) with check(public.is_owner());
create policy staff_availability_member_read on public.staff_availability for select to authenticated using(active);
create policy staff_availability_staff_manage on public.staff_availability for all to authenticated
using(staff_id=(select auth.uid()) and public.current_app_role() in ('pt'::public.app_role,'dietitian'::public.app_role))
with check(staff_id=(select auth.uid()) and public.current_app_role() in ('pt'::public.app_role,'dietitian'::public.app_role));
create policy staff_availability_owner_read on public.staff_availability for select to authenticated using(public.is_owner());

-- Members can identify only staff who have explicitly published active hours.
create policy profiles_select_published_staff on public.profiles
for select to authenticated
using (
 role in ('pt'::public.app_role,'dietitian'::public.app_role)
 and exists (
  select 1 from public.staff_availability a
  where a.staff_id = profiles.id and a.active
 )
);

commit;
