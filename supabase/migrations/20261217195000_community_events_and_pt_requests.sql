-- Salon toplulugu, etkinlikler, katilim ve PT gorusme bildirimleri.
-- Canli veritabanina otomatik uygulanmaz; PR ile incelemeye sunulur.

create table if not exists public.community_messages (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null references public.profiles(id) on delete cascade,
  sender_name text not null default 'Kullanici',
  sender_role public.app_role not null,
  body text not null check (char_length(btrim(body)) between 1 and 2000),
  created_at timestamptz not null default now()
);

create index if not exists community_messages_created_at_idx
  on public.community_messages (created_at desc);

create table if not exists public.community_events (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(btrim(title)) between 3 and 100),
  description text not null default '' check (char_length(description) <= 2000),
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  location text not null default '' check (char_length(location) <= 160),
  capacity integer check (capacity is null or capacity between 2 and 500),
  created_by uuid not null references public.profiles(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint community_events_time_valid check (ends_at > starts_at)
);

create index if not exists community_events_starts_at_idx
  on public.community_events (starts_at);

create table if not exists public.community_event_attendees (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.community_events(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  display_name text not null default 'Kullanici',
  created_at timestamptz not null default now(),
  unique (event_id, user_id)
);

create index if not exists community_event_attendees_event_idx
  on public.community_event_attendees (event_id);

alter table public.community_messages enable row level security;
alter table public.community_events enable row level security;
alter table public.community_event_attendees enable row level security;

-- Supabase may grant new public-schema tables to anon by default; explicitly deny it.
revoke all on table public.community_messages, public.community_events, public.community_event_attendees from public, anon;

-- Tek salon: aktif uyeler ve salon personeli topluluk alanina erisebilir.
drop policy if exists community_messages_read_authorized on public.community_messages;
create policy community_messages_read_authorized
  on public.community_messages for select to authenticated
  using (
    public.current_app_role() in ('owner'::public.app_role, 'pt'::public.app_role,
      'dietitian'::public.app_role, 'reception'::public.app_role)
    or (
      public.current_app_role() = 'member'::public.app_role
      and exists (
        select 1 from public.memberships m
        where m.member_id = (select auth.uid())
          and m.status = 'active'::public.membership_status
          and m.starts_at <= now() and m.ends_at > now()
      )
    )
  );

drop policy if exists community_messages_insert_self_authorized on public.community_messages;
create policy community_messages_insert_self_authorized
  on public.community_messages for insert to authenticated
  with check (
    sender_id = (select auth.uid())
    and (
      public.current_app_role() in ('owner'::public.app_role, 'pt'::public.app_role,
        'dietitian'::public.app_role, 'reception'::public.app_role)
      or (
        public.current_app_role() = 'member'::public.app_role
        and exists (
          select 1 from public.memberships m
          where m.member_id = (select auth.uid())
            and m.status = 'active'::public.membership_status
            and m.starts_at <= now() and m.ends_at > now()
        )
      )
    )
  );

drop policy if exists community_events_read_authorized on public.community_events;
create policy community_events_read_authorized
  on public.community_events for select to authenticated
  using (
    public.current_app_role() in ('owner'::public.app_role, 'pt'::public.app_role,
      'dietitian'::public.app_role, 'reception'::public.app_role)
    or (
      public.current_app_role() = 'member'::public.app_role
      and exists (
        select 1 from public.memberships m
        where m.member_id = (select auth.uid())
          and m.status = 'active'::public.membership_status
          and m.starts_at <= now() and m.ends_at > now()
      )
    )
  );

drop policy if exists community_events_staff_create on public.community_events;
create policy community_events_staff_create
  on public.community_events for insert to authenticated
  with check (
    created_by = (select auth.uid())
    and public.current_app_role() in ('owner'::public.app_role, 'pt'::public.app_role,
      'dietitian'::public.app_role, 'reception'::public.app_role)
  );

drop policy if exists community_events_owner_or_creator_update on public.community_events;
create policy community_events_owner_or_creator_update
  on public.community_events for update to authenticated
  using (
    public.is_owner()
    or (created_by = (select auth.uid())
      and public.current_app_role() in ('pt'::public.app_role, 'dietitian'::public.app_role, 'reception'::public.app_role))
  )
  with check (
    public.is_owner()
    or (created_by = (select auth.uid())
      and public.current_app_role() in ('pt'::public.app_role, 'dietitian'::public.app_role, 'reception'::public.app_role))
  );

drop policy if exists community_events_owner_or_creator_delete on public.community_events;
create policy community_events_owner_or_creator_delete
  on public.community_events for delete to authenticated
  using (
    public.is_owner()
    or (created_by = (select auth.uid())
      and public.current_app_role() in ('pt'::public.app_role, 'dietitian'::public.app_role, 'reception'::public.app_role))
  );

drop policy if exists community_event_attendees_read_authorized on public.community_event_attendees;
create policy community_event_attendees_read_authorized
  on public.community_event_attendees for select to authenticated
  using (
    public.current_app_role() in ('owner'::public.app_role, 'pt'::public.app_role,
      'dietitian'::public.app_role, 'reception'::public.app_role)
    or (
      public.current_app_role() = 'member'::public.app_role
      and exists (
        select 1 from public.memberships m
        where m.member_id = (select auth.uid())
          and m.status = 'active'::public.membership_status
          and m.starts_at <= now() and m.ends_at > now()
      )
    )
  );

drop policy if exists community_event_attendees_join_self on public.community_event_attendees;
create policy community_event_attendees_join_self
  on public.community_event_attendees for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and exists (
      select 1 from public.community_events e where e.id = event_id and e.starts_at > now()
    )
    and (
      public.current_app_role() in ('owner'::public.app_role, 'pt'::public.app_role,
        'dietitian'::public.app_role, 'reception'::public.app_role)
      or (
        public.current_app_role() = 'member'::public.app_role
        and exists (
          select 1 from public.memberships m
          where m.member_id = (select auth.uid())
            and m.status = 'active'::public.membership_status
            and m.starts_at <= now() and m.ends_at > now()
        )
      )
    )
  );

drop policy if exists community_event_attendees_leave_self on public.community_event_attendees;
create policy community_event_attendees_leave_self
  on public.community_event_attendees for delete to authenticated
  using (user_id = (select auth.uid()) or public.is_owner());

-- Validate event dates in the database, not only in the Flutter form.
create or replace function public.community_guard_event_dates()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  if new.starts_at <= now() or new.starts_at > now() + interval '365 days' then
    raise exception 'Event start must be within the next 365 days';
  end if;
  if new.ends_at <= new.starts_at or new.ends_at > new.starts_at + interval '24 hours' then
    raise exception 'Event duration must be between 0 and 24 hours';
  end if;
  if tg_op = 'UPDATE' then
    new.updated_at := now();
  end if;
  return new;
end;
$$;

revoke all on function public.community_guard_event_dates() from public, anon, authenticated;
drop trigger if exists community_event_dates_guard on public.community_events;
create trigger community_event_dates_guard
  before insert or update on public.community_events
  for each row execute function public.community_guard_event_dates();

-- Store a server-derived attendee name so members can see the participant list
-- without granting broad profile-directory access.
create or replace function public.community_prepare_attendee()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null or new.user_id <> auth.uid() then
    raise exception 'Not authorized';
  end if;
  select p.full_name into new.display_name
  from public.profiles p where p.id = auth.uid();
  if new.display_name is null then
    raise exception 'Profile not found';
  end if;
  return new;
end;
$$;

revoke all on function public.community_prepare_attendee() from public, anon, authenticated;
drop trigger if exists community_event_attendee_prepare on public.community_event_attendees;
create trigger community_event_attendee_prepare
  before insert on public.community_event_attendees
  for each row execute function public.community_prepare_attendee();

-- Lock the event row while checking capacity to prevent concurrent overbooking.
create or replace function public.community_guard_event_capacity()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_capacity integer;
  v_starts_at timestamptz;
  v_count integer;
begin
  select capacity, starts_at into v_capacity, v_starts_at
  from public.community_events where id = new.event_id for update;
  if not found or v_starts_at <= now() then
    raise exception 'Event is not open for registration';
  end if;
  if v_capacity is not null then
    select count(*) into v_count
    from public.community_event_attendees where event_id = new.event_id;
    if v_count >= v_capacity then
      raise exception 'Event capacity is full';
    end if;
  end if;
  return new;
end;
$$;

revoke all on function public.community_guard_event_capacity() from public, anon, authenticated;
drop trigger if exists community_event_capacity_guard on public.community_event_attendees;
create trigger community_event_capacity_guard
  before insert on public.community_event_attendees
  for each row execute function public.community_guard_event_capacity();

-- PT meeting requests are limited to an active membership and the member's active PT.
drop policy if exists appointments_member_request on public.pt_appointments;
create policy appointments_member_request
  on public.pt_appointments for insert to authenticated
  with check (
    member_id = (select auth.uid())
    and status = 'pending'
    and starts_at > now()
    and ends_at > starts_at
    and ends_at <= starts_at + interval '2 hours'
    and char_length(coalesce(member_note, '')) <= 500
    and exists (
      select 1 from public.pt_assignments a
      where a.staff_id = pt_appointments.pt_id
        and a.member_id = (select auth.uid())
        and a.staff_role = 'pt'::public.app_role
        and a.active
        and a.starts_on <= current_date
        and (a.ends_on is null or a.ends_on >= current_date)
    )
    and exists (
      select 1 from public.memberships m
      where m.member_id = (select auth.uid())
        and m.status = 'active'::public.membership_status
        and m.starts_at <= now() and m.ends_at > now()
    )
  );

-- Keep the existing server-side booking workflow, adding date-valid assignment and note bounds.
create or replace function public.member_request_pt_appointment(
  target_pt uuid,
  appointment_start timestamptz,
  member_message text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  new_id uuid;
  appointment_end timestamptz;
  local_start timestamp;
  local_end timestamp;
  day_number integer;
begin
  if (select auth.uid()) is null
     or public.current_app_role() is distinct from 'member'::public.app_role then
    raise exception 'Member role required' using errcode = '42501';
  end if;
  if appointment_start is null
     or appointment_start <= now()
     or appointment_start > now() + interval '90 days' then
    raise exception 'Appointment date is outside the allowed range';
  end if;
  if char_length(coalesce(member_message, '')) > 500 then
    raise exception 'Appointment note is too long';
  end if;
  if not exists (
    select 1 from public.pt_assignments a
    where a.staff_id = target_pt
      and a.member_id = (select auth.uid())
      and a.staff_role = 'pt'::public.app_role
      and a.active
      and a.starts_on <= appointment_start::date
      and (a.ends_on is null or a.ends_on >= appointment_start::date)
  ) then
    raise exception 'This PT is not assigned to the member' using errcode = '42501';
  end if;
  appointment_end := appointment_start + interval '60 minutes';
  perform pg_advisory_xact_lock(hashtextextended('pt:' || target_pt::text, 0));
  perform pg_advisory_xact_lock(hashtextextended('member:' || (select auth.uid())::text, 0));
  if not exists (
    select 1 from public.memberships m
    where m.member_id = (select auth.uid())
      and m.status = 'active'::public.membership_status
      and m.starts_at <= appointment_start
      and m.ends_at >= appointment_end
  ) then
    raise exception 'An active membership covering the appointment is required';
  end if;
  local_start := appointment_start at time zone 'Europe/Istanbul';
  local_end := appointment_end at time zone 'Europe/Istanbul';
  if local_end::date <> local_start::date then
    raise exception 'Appointment cannot cross midnight';
  end if;
  day_number := extract(isodow from local_start)::integer;
  if not exists (
    select 1 from public.staff_availability a
    where a.staff_id = target_pt and a.active and a.weekday = day_number
      and local_start::time >= a.starts_at and local_end::time <= a.ends_at
  ) then
    raise exception 'Selected time is outside published PT availability';
  end if;
  if exists (
    select 1 from public.pt_appointments p
    where (p.pt_id = target_pt or p.member_id = (select auth.uid()))
      and p.status in ('pending', 'confirmed')
      and p.starts_at < appointment_end and p.ends_at > appointment_start
  ) then
    raise exception 'PT already has an appointment at this time';
  end if;
  insert into public.pt_appointments(member_id, pt_id, starts_at, ends_at, status, member_note)
  values ((select auth.uid()), target_pt, appointment_start, appointment_end, 'pending', nullif(trim(member_message), ''))
  returning id into new_id;
  return new_id;
end;
$function$;

-- Trigger-only helpers: derive the sender identity from the protected profile,
-- and enqueue recipient-specific notifications without exposing write access.
create or replace function public.community_prepare_message()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null or new.sender_id <> auth.uid() then
    raise exception 'Not authorized';
  end if;
  select p.full_name, p.role into new.sender_name, new.sender_role
  from public.profiles p where p.id = auth.uid();
  if new.sender_role is null then
    raise exception 'Profile not found';
  end if;
  return new;
end;
$$;

revoke all on function public.community_prepare_message() from public, anon, authenticated;
drop trigger if exists community_messages_prepare on public.community_messages;
create trigger community_messages_prepare
  before insert on public.community_messages
  for each row execute function public.community_prepare_message();

create or replace function public.community_notify_message()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  insert into public.notification_outbox (recipient_id, event_type, title, body, dedupe_key)
  select p.id, 'community_message', 'Salon toplulugu',
    left(new.sender_name || ': ' || new.body, 240),
    'community-message:' || new.id::text || ':' || p.id::text
  from public.profiles p
  where p.id <> new.sender_id
    and (
      p.role in ('owner'::public.app_role, 'pt'::public.app_role,
        'dietitian'::public.app_role, 'reception'::public.app_role)
      or (
        p.role = 'member'::public.app_role
        and exists (
          select 1 from public.memberships m
          where m.member_id = p.id and m.status = 'active'::public.membership_status
            and m.starts_at <= now() and m.ends_at > now()
        )
      )
    );
  return new;
end;
$$;

revoke all on function public.community_notify_message() from public, anon, authenticated;
drop trigger if exists community_messages_notify on public.community_messages;
create trigger community_messages_notify
  after insert on public.community_messages
  for each row execute function public.community_notify_message();

create or replace function public.community_notify_event()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  insert into public.notification_outbox (recipient_id, event_type, title, body, dedupe_key)
  select p.id, 'community_event', 'Yeni salon etkinligi',
    left(new.title || ' • ' || to_char(new.starts_at at time zone 'UTC', 'DD.MM.YYYY HH24:MI'), 240),
    'community-event:' || new.id::text || ':' || p.id::text
  from public.profiles p
  where p.id <> new.created_by
    and (
      p.role in ('owner'::public.app_role, 'pt'::public.app_role,
        'dietitian'::public.app_role, 'reception'::public.app_role)
      or (
        p.role = 'member'::public.app_role
        and exists (
          select 1 from public.memberships m
          where m.member_id = p.id and m.status = 'active'::public.membership_status
            and m.starts_at <= now() and m.ends_at > now()
        )
      )
    );
  return new;
end;
$$;

revoke all on function public.community_notify_event() from public, anon, authenticated;
drop trigger if exists community_events_notify on public.community_events;
create trigger community_events_notify
  after insert on public.community_events
  for each row execute function public.community_notify_event();

create or replace function public.community_notify_rsvp()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_title text;
  v_creator uuid;
begin
  select title, created_by into v_title, v_creator
  from public.community_events where id = new.event_id;
  if v_creator is not null and v_creator <> new.user_id then
    insert into public.notification_outbox (recipient_id, event_type, title, body, dedupe_key)
    values (v_creator, 'community_event_rsvp', 'Etkinlige katilim',
      'Etkinligine yeni bir katilim var: ' || left(v_title, 160),
      'community-rsvp:' || new.id::text);
  end if;
  return new;
end;
$$;

revoke all on function public.community_notify_rsvp() from public, anon, authenticated;
drop trigger if exists community_event_rsvp_notify on public.community_event_attendees;
create trigger community_event_rsvp_notify
  after insert on public.community_event_attendees
  for each row execute function public.community_notify_rsvp();

-- Enable database change streams for the community screens where the publication exists.
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'community_messages') then
      alter publication supabase_realtime add table public.community_messages;
    end if;
    if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'community_events') then
      alter publication supabase_realtime add table public.community_events;
    end if;
    if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'community_event_attendees') then
      alter publication supabase_realtime add table public.community_event_attendees;
    end if;
  end if;
end;
$$;

grant select, insert on public.community_messages to authenticated;
grant select, insert, update, delete on public.community_events to authenticated;
grant select, insert, delete on public.community_event_attendees to authenticated;
