-- Stage 23: grant only the table operations already represented by authenticated RLS policies.
-- RLS remains enabled and continues to decide which rows each user may access.
-- Sensitive and RPC-only writes remain unavailable to direct client requests.
begin;

do $$
declare
  target record;
  operation text;
begin
  for target in
    select distinct schemaname, tablename
    from pg_policies
    where schemaname = 'public'
      and 'authenticated' = any(roles)
    order by schemaname, tablename
  loop
    if not coalesce((
      select c.relrowsecurity
      from pg_class c
      join pg_namespace n on n.oid = c.relnamespace
      where n.nspname = target.schemaname
        and c.relname = target.tablename
        and c.relkind = 'r'
    ), false) then
      raise exception 'Refusing to grant client privileges without RLS: %.%',
        target.schemaname, target.tablename;
    end if;

    foreach operation in array array['SELECT', 'INSERT', 'UPDATE', 'DELETE']
    loop
      if exists (
        select 1
        from pg_policies p
        where p.schemaname = target.schemaname
          and p.tablename = target.tablename
          and 'authenticated' = any(p.roles)
          and p.cmd in (operation, 'ALL')
      )
      and target.tablename <> 'profiles'
      and not (
        (target.tablename in ('consents', 'contracts', 'health_forms')
          and operation in ('INSERT', 'UPDATE', 'DELETE'))
        or (target.tablename = 'memberships'
          and operation in ('INSERT', 'UPDATE', 'DELETE'))
        or (target.tablename = 'freeze_requests' and operation = 'UPDATE')
        or (target.tablename = 'checkins' and operation in ('INSERT', 'UPDATE', 'DELETE'))
        or (target.tablename = 'pt_appointments' and operation = 'INSERT')
        or (target.tablename = 'notification_outbox'
          and operation in ('INSERT', 'UPDATE', 'DELETE'))
      )
      then
        execute format(
          'grant %s on table %I.%I to authenticated',
          operation, target.schemaname, target.tablename
        );
      end if;
    end loop;
  end loop;
end;
$$;

-- Profile directory access is column-scoped: members may update their contact/name
-- fields but cannot read birth dates or change authorization-sensitive role fields.
revoke all privileges on table public.profiles from authenticated;
revoke select (id, full_name, phone, birth_date, role, avatar_url, created_at, updated_at)
  on table public.profiles from authenticated;
revoke insert (id, full_name, phone, birth_date, role, avatar_url, created_at, updated_at)
  on table public.profiles from authenticated;
revoke update (id, full_name, phone, birth_date, role, avatar_url, created_at, updated_at)
  on table public.profiles from authenticated;
grant select (id, full_name, phone, role, avatar_url, created_at, updated_at)
  on table public.profiles to authenticated;
grant update (full_name, phone, avatar_url)
  on table public.profiles to authenticated;

-- Remove non-application privileges that bypass row-level access checks or alter schema objects.
revoke maintain, references, trigger, truncate on all tables in schema public from anon, authenticated;

-- Preserve the explicit RPC-only boundary even if an earlier grant existed.
revoke insert, update, delete on table
  public.consents,
  public.contracts,
  public.health_forms,
  public.memberships,
  public.checkins,
  public.notification_outbox
from authenticated;
revoke update on table public.freeze_requests from authenticated;
revoke insert on table public.pt_appointments from authenticated;

commit;
