-- Add explicit validity windows to PT/dietitian assignments.
-- Existing assignments remain active from their creation date with no forced end date.
begin;

alter table public.pt_assignments
  add column if not exists starts_on date not null default current_date,
  add column if not exists ends_on date;

alter table public.pt_assignments
  drop constraint if exists pt_assignments_validity_dates_check;
alter table public.pt_assignments
  add constraint pt_assignments_validity_dates_check
  check (ends_on is null or ends_on >= starts_on);

create index if not exists pt_assignments_validity_idx
  on public.pt_assignments(staff_id, member_id, staff_role, starts_on, ends_on)
  where active;

create or replace function public.has_active_assignment(
  target_member uuid,
  allowed_roles public.app_role[] default array['pt','dietitian']::public.app_role[]
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.pt_assignments a
    where a.staff_id = (select auth.uid())
      and a.member_id = target_member
      and a.active
      and a.staff_role = any(allowed_roles)
      and a.starts_on <= current_date
      and (a.ends_on is null or a.ends_on >= current_date)
  )
$$;

-- Assignment authorization is only needed by authenticated staff and RLS policies.
revoke all on function public.has_active_assignment(uuid, public.app_role[]) from public, anon;
grant execute on function public.has_active_assignment(uuid, public.app_role[]) to authenticated;

commit;
