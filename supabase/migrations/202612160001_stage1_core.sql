-- 202612160001_stage1_core.sql
-- Stage 1 core schema. Apply with: supabase db push (after linking a project).
begin;

create extension if not exists pgcrypto with schema extensions;

create type public.app_role as enum ('member', 'pt', 'dietitian', 'owner', 'reception');
create type public.membership_status as enum ('active', 'frozen', 'ended');
create type public.freeze_request_status as enum ('pending', 'approved', 'rejected');
create type public.consent_type as enum ('kvkk', 'health_data');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null,
  phone text,
  birth_date date,
  role public.app_role not null default 'member',
  avatar_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Create a member profile automatically after Supabase Auth registration.
-- Role is hard-coded to member; client metadata cannot grant staff privileges.
create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles(id, full_name, role)
  values (
    new.id,
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''), 'Yeni Üye'),
    'member'::public.app_role
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_auth_user();

create table public.membership_packages (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  duration_days integer not null check (duration_days > 0),
  price numeric(10,2) not null default 0 check (price >= 0),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.gym_settings (
  id uuid primary key default gen_random_uuid(),
  gym_name text not null default 'Gym App',
  capacity integer not null default 100 check (capacity > 0),
  opening_hours jsonb not null default '{}'::jsonb,
  freeze_limit_days integer not null default 30 check (freeze_limit_days >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.memberships (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references public.profiles(id) on delete restrict,
  package_id uuid references public.membership_packages(id) on delete set null,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  status public.membership_status not null default 'active',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint membership_dates_valid check (ends_at > starts_at)
);
create index memberships_member_status_idx on public.memberships(member_id, status);
create index memberships_ends_at_idx on public.memberships(ends_at);

create table public.checkins (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references public.profiles(id) on delete restrict,
  checked_in_at timestamptz not null default now(),
  checked_out_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint checkin_time_valid check (checked_out_at is null or checked_out_at >= checked_in_at)
);
create index checkins_member_time_idx on public.checkins(member_id, checked_in_at desc);
create index checkins_open_idx on public.checkins(checked_out_at) where checked_out_at is null;

-- Token contents are generated and redeemed only by trusted Edge Functions.
create table public.qr_tokens (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references public.profiles(id) on delete cascade,
  token_hash text not null unique,
  expires_at timestamptz not null,
  redeemed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index qr_tokens_expiry_idx on public.qr_tokens(expires_at);

create table public.health_forms (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null unique references public.profiles(id) on delete cascade,
  answers jsonb not null default '{}'::jsonb,
  risk_level text not null default 'unknown'
    check (risk_level in ('unknown', 'low', 'moderate', 'high')),
  submitted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.consents (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references public.profiles(id) on delete cascade,
  consent_kind public.consent_type not null,
  version text not null,
  accepted boolean not null,
  accepted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint accepted_consent_has_timestamp check (not accepted or accepted_at is not null)
);
create index consents_member_kind_idx on public.consents(member_id, consent_kind);

create table public.contracts (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references public.profiles(id) on delete cascade,
  contract_version text not null,
  contract_text_hash text not null,
  signature_data text not null,
  signed_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index contracts_member_signed_idx on public.contracts(member_id, signed_at desc);

create table public.audit_log (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid references auth.users(id) on delete set null,
  action text not null,
  resource_type text not null,
  resource_id uuid,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create index audit_log_actor_time_idx on public.audit_log(actor_id, created_at desc);

create or replace function public.set_updated_at()
returns trigger language plpgsql set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

do $$
declare t text;
begin
  foreach t in array array[
    'profiles','membership_packages','memberships','checkins','qr_tokens','gym_settings',
    'health_forms','consents','contracts'
  ] loop
    execute format(
      'create trigger %I before update on public.%I for each row execute function public.set_updated_at()',
      t || '_set_updated_at', t
    );
  end loop;
end;
$$;

-- SECURITY DEFINER helpers avoid recursive RLS evaluation. The role is read
-- from the protected profile row and cannot be supplied by the client.
create or replace function public.current_app_role()
returns public.app_role
language sql stable security definer
set search_path = ''
as $$
  select p.role from public.profiles p where p.id = (select auth.uid())
$$;

create or replace function public.is_owner()
returns boolean language sql stable security definer
set search_path = ''
as $$
  select coalesce(public.current_app_role() = 'owner'::public.app_role, false)
$$;

-- Assignment table is included now so all access checks are enforceable.
create table public.pt_assignments (
  id uuid primary key default gen_random_uuid(),
  staff_id uuid not null references public.profiles(id) on delete cascade,
  member_id uuid not null references public.profiles(id) on delete cascade,
  staff_role public.app_role not null check (staff_role in ('pt','dietitian')),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(staff_id, member_id, staff_role)
);
create index pt_assignments_staff_member_idx on public.pt_assignments(staff_id, member_id) where active;

create or replace function public.has_active_assignment(target_member uuid, allowed_roles public.app_role[] default array['pt','dietitian']::public.app_role[])
returns boolean language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.pt_assignments a
    where a.staff_id = (select auth.uid())
      and a.member_id = target_member
      and a.active
      and a.staff_role = any(allowed_roles)
  )
$$;

create trigger pt_assignments_set_updated_at before update on public.pt_assignments
for each row execute function public.set_updated_at();

-- Prevent users from changing their own role through profile updates.
create or replace function public.protect_profile_role()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if (select auth.uid()) = old.id and new.role is distinct from old.role then
    raise exception 'Profile role cannot be changed by the account owner';
  end if;
  return new;
end;
$$;
create trigger profiles_protect_role before update on public.profiles
for each row execute function public.protect_profile_role();

alter table public.profiles enable row level security;
alter table public.membership_packages enable row level security;
alter table public.memberships enable row level security;
alter table public.gym_settings enable row level security;
alter table public.checkins enable row level security;
alter table public.qr_tokens enable row level security;
alter table public.health_forms enable row level security;
alter table public.consents enable row level security;
alter table public.contracts enable row level security;
alter table public.audit_log enable row level security;
alter table public.pt_assignments enable row level security;

-- Profiles: self, assigned staff, owner. Reception receives directory access.
create policy profiles_select_self_staff_owner_reception on public.profiles
for select to authenticated
using (
  id = (select auth.uid())
  or public.is_owner()
  or public.has_active_assignment(id)
  or public.current_app_role() = 'reception'::public.app_role
);
create policy profiles_insert_self_member on public.profiles
for insert to authenticated
with check (id = (select auth.uid()) and role = 'member'::public.app_role);
create policy profiles_update_self on public.profiles
for update to authenticated
using (id = (select auth.uid()))
with check (id = (select auth.uid()));
create policy profiles_update_owner on public.profiles
for update to authenticated
using (public.is_owner())
with check (public.is_owner());

-- Gym settings are readable by signed-in users; only owner may change them.\ncreate policy gym_settings_select_authenticated on public.gym_settings for select to authenticated using (true);\ncreate policy gym_settings_owner_manage on public.gym_settings for all to authenticated using (public.is_owner()) with check (public.is_owner());\n\n-- Packages are visible to signed-in users; only owner manages them.
create policy packages_select_authenticated on public.membership_packages
for select to authenticated using (true);
create policy packages_owner_manage on public.membership_packages
for all to authenticated
using (public.is_owner()) with check (public.is_owner());

create policy memberships_select_member_staff_owner on public.memberships
for select to authenticated
using (
  member_id = (select auth.uid())
  or public.is_owner()
  or public.has_active_assignment(member_id)
  or public.current_app_role() = 'reception'::public.app_role
);
create policy memberships_owner_manage on public.memberships
for all to authenticated
using (public.is_owner()) with check (public.is_owner());

create policy checkins_select_member_staff_owner_reception on public.checkins
for select to authenticated
using (
  member_id = (select auth.uid())
  or public.is_owner()
  or public.has_active_assignment(member_id)
  or public.current_app_role() = 'reception'::public.app_role
);
create policy checkins_owner_reception_insert on public.checkins
for insert to authenticated
with check (
  public.is_owner()
  or public.current_app_role() = 'reception'::public.app_role
);
create policy checkins_owner_reception_update on public.checkins
for update to authenticated
using (
  public.is_owner()
  or public.current_app_role() = 'reception'::public.app_role
)
with check (
  public.is_owner()
  or public.current_app_role() = 'reception'::public.app_role
);

-- No client policy on qr_tokens: only Edge Functions using server credentials.
-- Health forms: member and assigned PT/dietitian direct access.
create policy health_forms_select_member_assigned_staff on public.health_forms
for select to authenticated
using (
  member_id = (select auth.uid())
  or public.has_active_assignment(member_id)
);
create policy health_forms_insert_member on public.health_forms
for insert to authenticated
with check (member_id = (select auth.uid()));
create policy health_forms_update_member_assigned_staff on public.health_forms
for update to authenticated
using (
  member_id = (select auth.uid())
  or public.has_active_assignment(member_id)
)
with check (
  member_id = (select auth.uid())
  or public.has_active_assignment(member_id)
);
-- Deliberately no owner SELECT policy here. PostgreSQL SELECT triggers are not
-- a reliable audit mechanism. Owner access is exclusively through the RPC below.

create policy consents_select_member_owner on public.consents
for select to authenticated
using (member_id = (select auth.uid()) or public.is_owner());
create policy consents_insert_member on public.consents
for insert to authenticated
with check (member_id = (select auth.uid()));
create policy consents_owner_manage on public.consents
for all to authenticated
using (public.is_owner()) with check (public.is_owner());

create policy contracts_select_member_owner on public.contracts
for select to authenticated
using (member_id = (select auth.uid()) or public.is_owner());
create policy contracts_insert_member on public.contracts
for insert to authenticated
with check (member_id = (select auth.uid()));
create policy contracts_owner_manage on public.contracts
for all to authenticated
using (public.is_owner()) with check (public.is_owner());

create policy assignments_select_related_owner on public.pt_assignments
for select to authenticated
using (staff_id = (select auth.uid()) or member_id = (select auth.uid()) or public.is_owner());
create policy assignments_owner_manage on public.pt_assignments
for all to authenticated
using (public.is_owner()) with check (public.is_owner());

-- Return only the aggregate occupancy percentage, never other members' check-in rows.
create or replace function public.get_gym_occupancy()
returns integer
language sql stable security definer
set search_path = ''
as $
  select case
    when coalesce((select gs.capacity from public.gym_settings gs order by gs.created_at limit 1), 0) <= 0 then null
    else least(100, round(
      (select count(*)::numeric from public.checkins c where c.checked_out_at is null) * 100
      / (select gs.capacity::numeric from public.gym_settings gs order by gs.created_at limit 1)
    )::integer)
  end
$;
revoke all on function public.get_gym_occupancy() from public;
grant execute on function public.get_gym_occupancy() to authenticated;

-- Audit rows can only be written by trusted database functions/service role.
create policy audit_log_owner_read on public.audit_log
for select to authenticated using (public.is_owner());

create or replace function public.owner_get_health_form(target_member uuid)
returns setof public.health_forms
language plpgsql security definer
set search_path = ''
as $$
begin
  if not public.is_owner() then
    raise exception 'Owner role required' using errcode = '42501';
  end if;

  insert into public.audit_log(actor_id, action, resource_type, resource_id, details)
  select (select auth.uid()), 'read', 'health_forms', h.id,
         jsonb_build_object('member_id', h.member_id)
  from public.health_forms h
  where h.member_id = target_member;

  return query
    select h.* from public.health_forms h
    where h.member_id = target_member;
end;
$$;
revoke all on function public.owner_get_health_form(uuid) from public;
grant execute on function public.owner_get_health_form(uuid) to authenticated;

-- Reception must not receive birth dates or other non-directory columns.
-- Column grants complement RLS; RLS alone cannot hide individual columns.
revoke select on table public.profiles from anon, authenticated;
grant select (id, full_name, phone, role, avatar_url) on table public.profiles to authenticated;

-- Default privileges are intentionally not broadened. Supabase grants table
-- access separately; RLS remains the row-level boundary.
commit();
