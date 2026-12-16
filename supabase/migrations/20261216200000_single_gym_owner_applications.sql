-- Single-gym owner application workflow.
-- Applicants cannot grant themselves owner privileges. Approval is performed
-- manually by the platform operator through the Supabase SQL editor.
begin;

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

-- Authenticated users may only see their own application after approval links
-- the application to a profile in a later phase. For now all review is private
-- to the platform operator via the SQL editor/service role.
create or replace function public.submit_owner_application(
  applicant_name text,
  applicant_email text,
  requested_gym_name text,
  requested_gym_address text,
  requested_gym_phone text,
  registration_number text default null
) returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  new_application_id uuid;
  normalized_email text := lower(trim(coalesce(applicant_email, '')));
begin
  if char_length(trim(coalesce(applicant_name, ''))) not between 2 and 100
     or normalized_email !~ '^[^[:space:]@]+@[^[:space:]@]+\\.[^[:space:]@]+$'
     or char_length(trim(coalesce(requested_gym_name, ''))) not between 2 and 120
     or char_length(trim(coalesce(requested_gym_address, ''))) not between 8 and 300
     or char_length(trim(coalesce(requested_gym_phone, ''))) not between 7 and 30
     or char_length(coalesce(registration_number, '')) > 80 then
    raise exception 'Başvuru bilgilerini kontrol edin.' using errcode = '22023';
  end if;

  if exists (select 1 from public.profiles where role = 'owner'::public.app_role)
     or exists (select 1 from public.owner_applications where status = 'approved') then
    raise exception 'Bu salon için zaten onaylanmış bir yönetici bulunuyor.';
  end if;

  perform pg_advisory_xact_lock(hashtextextended(normalized_email, 0));
  if exists (
    select 1 from public.owner_applications
    where email = normalized_email and status = 'pending'
  ) then
    raise exception 'Bu e-posta için bekleyen bir başvuru zaten var.';
  end if;

  insert into public.owner_applications(
    applicant_name, email, gym_name, gym_address, gym_phone, business_registration_number
  ) values (
    trim(applicant_name), normalized_email, trim(requested_gym_name),
    trim(requested_gym_address), trim(requested_gym_phone),
    nullif(trim(coalesce(registration_number, '')), '')
  ) returning id into new_application_id;

  return new_application_id;
end;
$$;

revoke all on function public.submit_owner_application(text,text,text,text,text,text) from public;
grant execute on function public.submit_owner_application(text,text,text,text,text,text) to anon, authenticated;

commit;
