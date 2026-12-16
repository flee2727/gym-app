-- Stage 3: member calendar, group classes, appointment requests and operations inbox.
begin;

create table public.group_classes (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text,
  instructor_id uuid references public.profiles(id) on delete set null,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  capacity integer not null check (capacity between 1 and 500),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at > starts_at)
);
create index group_classes_starts_idx on public.group_classes(starts_at) where active;

create table public.class_bookings (
  id uuid primary key default gen_random_uuid(),
  class_id uuid not null references public.group_classes(id) on delete cascade,
  member_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'booked' check (status in ('booked','cancelled','attended','no_show')),
  booked_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(class_id, member_id)
);
create index class_bookings_member_idx on public.class_bookings(member_id, booked_at desc);

create table public.pt_appointments (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references public.profiles(id) on delete cascade,
  pt_id uuid not null references public.profiles(id) on delete cascade,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  status text not null default 'pending' check (status in ('pending','confirmed','cancelled','completed')),
  member_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at > starts_at)
);
create index pt_appointments_member_idx on public.pt_appointments(member_id, starts_at);
create index pt_appointments_pt_idx on public.pt_appointments(pt_id, starts_at);

create table public.freeze_requests (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references public.profiles(id) on delete cascade,
  starts_on date not null,
  ends_on date not null,
  reason text,
  status public.freeze_request_status not null default 'pending',
  reviewed_by uuid references public.profiles(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_on >= starts_on)
);

create table public.announcements (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  body text not null,
  published boolean not null default false,
  published_at timestamptz,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.complaints (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references public.profiles(id) on delete cascade,
  subject text not null,
  message text not null,
  status text not null default 'open' check (status in ('open','in_progress','resolved','closed')),
  staff_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

do $$
declare t text;
begin
  foreach t in array array['group_classes','class_bookings','pt_appointments','freeze_requests','announcements','complaints'] loop
    execute format('create trigger %I before update on public.%I for each row execute function public.set_updated_at()', t || '_set_updated_at', t);
  end loop;
end;
$$;

alter table public.group_classes enable row level security;
alter table public.class_bookings enable row level security;
alter table public.pt_appointments enable row level security;
alter table public.freeze_requests enable row level security;
alter table public.announcements enable row level security;
alter table public.complaints enable row level security;

create policy classes_read_signed_in on public.group_classes for select to authenticated using (active or public.is_owner());
create policy classes_owner_manage on public.group_classes for all to authenticated using (public.is_owner()) with check (public.is_owner());

create policy bookings_read_related on public.class_bookings for select to authenticated
using (member_id = (select auth.uid()) or public.is_owner());
create policy bookings_member_create on public.class_bookings for insert to authenticated
with check (member_id = (select auth.uid()) and status = 'booked');
create policy bookings_member_cancel on public.class_bookings for update to authenticated
using (member_id = (select auth.uid())) with check (member_id = (select auth.uid()) and status = 'cancelled');
create policy bookings_owner_manage on public.class_bookings for all to authenticated
using (public.is_owner()) with check (public.is_owner());

create policy appointments_read_participants on public.pt_appointments for select to authenticated
using (member_id = (select auth.uid()) or pt_id = (select auth.uid()) or public.is_owner());
create policy appointments_member_request on public.pt_appointments for insert to authenticated
with check (
  member_id = (select auth.uid()) and status = 'pending'
  and exists (select 1 from public.pt_assignments a where a.staff_id = pt_id and a.member_id = (select auth.uid()) and a.staff_role = 'pt' and a.active)
);
create policy appointments_pt_update on public.pt_appointments for update to authenticated
using (pt_id = (select auth.uid()) and public.has_active_assignment(member_id, array['pt']::public.app_role[]))
with check (pt_id = (select auth.uid()) and public.has_active_assignment(member_id, array['pt']::public.app_role[]));
create policy appointments_owner_manage on public.pt_appointments for all to authenticated
using (public.is_owner()) with check (public.is_owner());

create policy freeze_read_member_owner on public.freeze_requests for select to authenticated
using (member_id = (select auth.uid()) or public.is_owner());
create policy freeze_member_create on public.freeze_requests for insert to authenticated
with check (member_id = (select auth.uid()) and status = 'pending');
create policy freeze_owner_review on public.freeze_requests for update to authenticated
using (public.is_owner()) with check (public.is_owner());

create policy announcements_read_published on public.announcements for select to authenticated
using (published or public.is_owner());
create policy announcements_owner_manage on public.announcements for all to authenticated
using (public.is_owner()) with check (public.is_owner());

create policy complaints_read_related on public.complaints for select to authenticated
using (member_id = (select auth.uid()) or public.is_owner());
create policy complaints_member_create on public.complaints for insert to authenticated
with check (member_id = (select auth.uid()));
create policy complaints_owner_update on public.complaints for update to authenticated
using (public.is_owner()) with check (public.is_owner());

-- Enforce class capacity under a row lock to prevent concurrent overbooking.
create or replace function public.guard_class_booking_capacity()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare class_capacity integer; booked_count integer; class_active boolean;
begin
  select c.capacity, c.active into class_capacity, class_active
  from public.group_classes c where c.id = new.class_id for update;
  if not found or not class_active then raise exception 'Class is not available'; end if;
  if new.status = 'booked' and (tg_op = 'INSERT' or old.status <> 'booked') then
    select count(*) into booked_count from public.class_bookings b
    where b.class_id = new.class_id and b.status = 'booked'
      and (tg_op = 'INSERT' or b.id <> old.id);
    if booked_count >= class_capacity then raise exception 'Class is full'; end if;
  end if;
  return new;
end;
$$;
create trigger class_booking_capacity_guard before insert or update on public.class_bookings
for each row execute function public.guard_class_booking_capacity();

commit;
