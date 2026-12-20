-- Restore schemas already used by the app before the privacy and retention migrations.
-- Existing installations keep their tables, grants and policies.
begin;

alter table public.gym_settings add column if not exists gym_address text;

do $$
begin
  if to_regclass('public.owner_applications') is null then
    create table public.owner_applications (
      id uuid primary key default gen_random_uuid(),
      applicant_name text not null check (char_length(trim(applicant_name)) between 2 and 100),
      email text not null,
      gym_name text not null check (char_length(trim(gym_name)) between 2 and 120),
      gym_address text not null check (char_length(trim(gym_address)) between 8 and 300),
      gym_phone text not null check (char_length(trim(gym_phone)) between 7 and 30),
      business_registration_number text,
      status text not null default 'pending' check (status in ('pending','approved','rejected')),
      review_note text,
      reviewed_at timestamptz,
      created_at timestamptz not null default now(),
      constraint owner_applications_email_normalized check (email = lower(trim(email)))
    );

    create index owner_applications_pending_created_idx
      on public.owner_applications(created_at desc) where status = 'pending';
    create unique index owner_applications_one_approved
      on public.owner_applications(status) where status = 'approved';

    alter table public.owner_applications enable row level security;
    revoke all on public.owner_applications from public, anon, authenticated;
    grant select on public.owner_applications to authenticated;
  end if;
end;
$$;

do $$
begin
  if to_regclass('public.staff_presence') is null then
    create table if not exists public.staff_presence (
      id uuid primary key default gen_random_uuid(),
      staff_id uuid not null references public.profiles(id) on delete cascade,
      checked_in_at timestamptz not null default now(),
      checked_out_at timestamptz,
      created_at timestamptz not null default now(),
      constraint staff_presence_checkout_after_checkin
        check (checked_out_at is null or checked_out_at >= checked_in_at)
    );

    create unique index if not exists staff_presence_one_open_per_staff
      on public.staff_presence(staff_id)
      where checked_out_at is null;
    create index if not exists staff_presence_recent_idx
      on public.staff_presence(checked_in_at desc);

    alter table public.staff_presence enable row level security;
    revoke all on table public.staff_presence from public, anon, authenticated;
    grant select on table public.staff_presence to authenticated;

    create policy staff_presence_owner_read
      on public.staff_presence for select to authenticated
      using (public.is_owner());

    create policy staff_presence_self_read
      on public.staff_presence for select to authenticated
      using (staff_id = (select auth.uid()));
  end if;
end;
$$;

commit;
