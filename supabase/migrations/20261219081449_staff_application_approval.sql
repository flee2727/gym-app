begin;
create table public.staff_applications (
  id uuid primary key default gen_random_uuid(),
  applicant_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  requested_role public.app_role not null check (requested_role in ('pt','dietitian','reception')),
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  created_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references public.profiles(id) on delete set null
);
create unique index staff_applications_one_pending on public.staff_applications(applicant_id) where status='pending';
alter table public.staff_applications enable row level security;
revoke all on public.staff_applications from public, anon, authenticated;
grant select on public.staff_applications to authenticated;
grant insert(requested_role), update(status) on public.staff_applications to authenticated;
create policy staff_applications_read on public.staff_applications for select to authenticated
  using (applicant_id=(select auth.uid()) or public.is_owner());
create policy staff_applications_submit on public.staff_applications for insert to authenticated
  with check (applicant_id=(select auth.uid()) and public.current_app_role()='member'::public.app_role and status='pending');
create policy staff_applications_review on public.staff_applications for update to authenticated
  using (public.is_owner() and status='pending')
  with check (public.is_owner() and status in ('approved','rejected'));

-- Owner review and role grant execute atomically. The existing audited role
-- RPC validates the real database role, not client-supplied metadata.
create function public.review_staff_application_trigger()
returns trigger language plpgsql security invoker set search_path='' as $$
begin
  if not coalesce(public.is_owner(), false) or old.status <> 'pending'
    or new.status not in ('approved','rejected') or old.applicant_id=(select auth.uid()) then
    raise exception 'Invalid staff application review' using errcode='42501';
  end if;
  if new.status='approved' then
    if not exists(select 1 from public.profiles where id=old.applicant_id and role='member'::public.app_role) then
      raise exception 'Applicant is not a member account';
    end if;
    perform public.owner_set_staff_role(old.applicant_id,old.requested_role);
  end if;
  new.reviewed_at := now();
  new.reviewed_by := (select auth.uid());
  return new;
end;
$$;
revoke all on function public.review_staff_application_trigger() from public, anon, authenticated;
create trigger review_staff_application before update of status on public.staff_applications
for each row execute function public.review_staff_application_trigger();
commit;
