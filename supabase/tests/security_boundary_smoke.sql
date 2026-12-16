-- Run after all migrations against a Supabase test database as postgres.
-- This is a schema/security-boundary smoke test; it does not replace role-switched RLS integration tests.
do $$
begin
  if not (select relrowsecurity from pg_class where oid='public.staff_shifts'::regclass) then
    raise exception 'RLS is not enabled on staff_shifts';
  end if;
  if not (select relrowsecurity from pg_class where oid='public.staff_leave_requests'::regclass) then
    raise exception 'RLS is not enabled on staff_leave_requests';
  end if;
  if exists (
    select 1 from pg_policies
    where schemaname='public' and tablename in ('staff_shifts','staff_leave_requests')
      and (coalesce(qual,'') not like '%is_owner%' or coalesce(with_check,'') not like '%is_owner%')
  ) then
    raise exception 'A staff shift/leave policy is not owner-gated';
  end if;
  if has_table_privilege('authenticated','public.pt_appointments','INSERT') then
    raise exception 'Authenticated clients still have direct PT appointment INSERT privilege';
  end if;
  if exists (
    select 1 from pg_policies
    where schemaname='public' and tablename='notification_outbox'
      and cmd in ('INSERT','UPDATE','DELETE','ALL')
      and 'authenticated' = any(roles)
  ) then
    raise exception 'Clients have a write policy on notification_outbox';
  end if;
  if exists (
    select 1 from pg_policies
    where schemaname='public' and tablename='health_forms'
      and cmd in ('SELECT','ALL')
      and coalesce(qual,'') like '%is_owner%'
  ) then
    raise exception 'Owner received direct health_forms SELECT access; use audited RPC only';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='owner_assign_membership' and p.prosecdef
  ) then
    raise exception 'Membership assignment RPC must be SECURITY DEFINER';
  end if;
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='member_request_pt_appointment' and p.prosecdef
  ) then
    raise exception 'PT appointment request RPC must be SECURITY DEFINER';
  end if;
  if not exists (
    select 1 from pg_trigger where tgname='class_booking_capacity_guard' and not tgisinternal
  ) then
    raise exception 'Group class capacity trigger is missing';
  end if;
end;
$$;
