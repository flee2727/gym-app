begin;

-- PT presence is an explicit in-app check-in/out signal, not GPS tracking.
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

drop policy if exists staff_presence_owner_read on public.staff_presence;
create policy staff_presence_owner_read
  on public.staff_presence for select to authenticated
  using (public.is_owner());

drop policy if exists staff_presence_self_read on public.staff_presence;
create policy staff_presence_self_read
  on public.staff_presence for select to authenticated
  using (staff_id = (select auth.uid()));

create or replace function public.pt_check_in()
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := (select auth.uid());
  presence_id uuid;
begin
  if actor is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if public.current_app_role() <> 'pt'::public.app_role then
    raise exception 'Only PT accounts can mark salon presence' using errcode = '42501';
  end if;

  insert into public.staff_presence(staff_id)
  values (actor)
  on conflict (staff_id) where checked_out_at is null do nothing
  returning id into presence_id;

  if presence_id is null then
    select id into presence_id
    from public.staff_presence
    where staff_id = actor and checked_out_at is null
    order by checked_in_at desc
    limit 1;
  end if;
  return presence_id;
end;
$$;
revoke all on function public.pt_check_in() from public, anon;
grant execute on function public.pt_check_in() to authenticated;

create or replace function public.pt_check_out()
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := (select auth.uid());
  presence_id uuid;
begin
  if actor is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if public.current_app_role() <> 'pt'::public.app_role then
    raise exception 'Only PT accounts can mark salon presence' using errcode = '42501';
  end if;

  update public.staff_presence
  set checked_out_at = now()
  where staff_id = actor and checked_out_at is null
  returning id into presence_id;

  if presence_id is null then
    raise exception 'No open salon presence found';
  end if;
  return presence_id;
end;
$$;
revoke all on function public.pt_check_out() from public, anon;
grant execute on function public.pt_check_out() to authenticated;

-- PTs may assign only themselves to active members, never another staff account.
drop policy if exists pt_self_assign_active_member_insert on public.pt_assignments;
create policy pt_self_assign_active_member_insert
  on public.pt_assignments for insert to authenticated
  with check (
    staff_id = (select auth.uid())
    and public.current_app_role() = 'pt'::public.app_role
    and staff_role = 'pt'::public.app_role
    and active = true
    and starts_on <= current_date
    and (ends_on is null or ends_on >= current_date)
    and exists (
      select 1 from public.profiles p
      where p.id = member_id and p.role = 'member'::public.app_role
    )
    and exists (
      select 1 from public.memberships m
      where m.member_id = pt_assignments.member_id
        and m.status = 'active'::public.membership_status
        and m.starts_at <= now()
        and m.ends_at > now()
    )
  );

drop policy if exists pt_self_assign_active_member_update on public.pt_assignments;
create policy pt_self_assign_active_member_update
  on public.pt_assignments for update to authenticated
  using (
    staff_id = (select auth.uid())
    and public.current_app_role() = 'pt'::public.app_role
    and staff_role = 'pt'::public.app_role
  )
  with check (
    staff_id = (select auth.uid())
    and public.current_app_role() = 'pt'::public.app_role
    and staff_role = 'pt'::public.app_role
    and active = true
    and starts_on <= current_date
    and (ends_on is null or ends_on >= current_date)
    and exists (
      select 1 from public.profiles p
      where p.id = member_id and p.role = 'member'::public.app_role
    )
    and exists (
      select 1 from public.memberships m
      where m.member_id = pt_assignments.member_id
        and m.status = 'active'::public.membership_status
        and m.starts_at <= now()
        and m.ends_at > now()
    )
  );

commit;
