-- Tek seferlik SQL: 202612200007 - 202612200012
-- Supabase -> SQL Editor -> New query -> tümünü yapıştırıp Run.
-- Migration araçları tekrar uygulamasın diye supabase/migrations dışında tutulur.

-- ===== supabase/migrations/202612200007_fix_member_nutrition_rls.sql =====
-- Fix member-facing nutrition policies. The previous member branches used
-- has_active_assignment(member_id, ...), which checks whether the current user
-- is assigned staff. For a member reading their own rows that is always false.
begin;

create or replace function public.member_has_active_pt(target_member uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.pt_assignments a
    join public.profiles p on p.id = a.staff_id and p.role = 'pt'::public.app_role
    where a.member_id = target_member
      and a.staff_role = 'pt'::public.app_role
      and a.active
      and a.starts_on <= current_date
      and (a.ends_on is null or a.ends_on >= current_date)
  )
$$;

revoke all on function public.member_has_active_pt(uuid) from public, anon;
grant execute on function public.member_has_active_pt(uuid) to authenticated;

drop policy if exists meals_read_member_dietitian_owner on public.meals;
create policy meals_read_member_dietitian_owner on public.meals
for select to authenticated using (
  (member_id = (select auth.uid()) and public.member_has_active_pt(member_id))
  or public.is_owner()
  or public.has_active_assignment(member_id, array['dietitian','pt']::public.app_role[])
);

drop policy if exists meals_member_insert on public.meals;
create policy meals_member_insert on public.meals
for insert to authenticated with check (
  member_id = (select auth.uid())
  and public.member_has_active_pt(member_id)
);

drop policy if exists meals_member_update on public.meals;
create policy meals_member_update on public.meals
for update to authenticated using (
  member_id = (select auth.uid())
  and public.member_has_active_pt(member_id)
) with check (
  member_id = (select auth.uid())
  and public.member_has_active_pt(member_id)
);

drop policy if exists water_logs_read_related on public.water_logs;
create policy water_logs_read_related on public.water_logs
for select to authenticated using (
  (member_id = (select auth.uid()) and public.member_has_active_pt(member_id))
  or public.is_owner()
  or public.has_active_assignment(member_id)
);

drop policy if exists water_logs_member_write on public.water_logs;
create policy water_logs_member_write on public.water_logs
for insert to authenticated with check (
  member_id = (select auth.uid())
  and public.member_has_active_pt(member_id)
);

drop policy if exists nutrition_plans_read_related on public.nutrition_plans;
create policy nutrition_plans_read_related on public.nutrition_plans
for select to authenticated using (
  (member_id = (select auth.uid()) and public.member_has_active_pt(member_id))
  or (staff_id = (select auth.uid()) and public.has_active_assignment(member_id, array['dietitian']::public.app_role[]))
  or public.is_owner()
);

drop policy if exists nutrition_plan_items_read_related on public.nutrition_plan_items;
create policy nutrition_plan_items_read_related on public.nutrition_plan_items
for select to authenticated using (
  exists (
    select 1 from public.nutrition_plans p
    where p.id = plan_id and (
      (p.member_id = (select auth.uid()) and public.member_has_active_pt(p.member_id))
      or (p.staff_id = (select auth.uid()) and public.has_active_assignment(p.member_id, array['dietitian']::public.app_role[]))
      or public.is_owner()
    )
  )
);

drop policy if exists meal_analyses_read_related on public.meal_analyses;
create policy meal_analyses_read_related on public.meal_analyses
for select to authenticated using (
  exists (
    select 1 from public.meals m
    where m.id = meal_id and (
      (m.member_id = (select auth.uid()) and public.member_has_active_pt(m.member_id))
      or public.is_owner()
      or public.has_active_assignment(m.member_id, array['dietitian','pt']::public.app_role[])
    )
  )
);

commit;

-- ===== supabase/migrations/202612200008_age_review_sets_birth_date.sql =====
-- Age review is the authorized place where a member's birth date is recorded.
-- Previously the RPC required profiles.birth_date to already match, but no
-- application path could write that column, so age verification was unreachable.
begin;

create or replace function public.owner_record_age_review(
  target_user uuid,
  reviewed_birth_date date,
  guardian_checked boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  existing_birth_date date;
begin
  if auth.uid() is null or not public.is_owner() or target_user = auth.uid() then
    raise exception 'Authorized owner required' using errcode = '42501';
  end if;
  if reviewed_birth_date is null
     or reviewed_birth_date < date '1900-01-01'
     or reviewed_birth_date > current_date
     or guardian_checked is null then
    raise exception 'Invalid review' using errcode = '22023';
  end if;

  select p.birth_date into existing_birth_date
  from public.profiles p
  where p.id = target_user and p.role = 'member'::public.app_role
  for update;
  if not found then
    raise exception 'Member account not found' using errcode = '22023';
  end if;

  if reviewed_birth_date > (current_date - interval '18 years')::date and not guardian_checked then
    raise exception 'Guardian verification required' using errcode = '22023';
  end if;

  update public.profiles
  set birth_date = reviewed_birth_date
  where id = target_user;

  insert into public.age_verification(
    user_id, verified_birth_date, verified_by, verified_at, guardian_verified_at, revoked_at
  ) values (
    target_user,
    reviewed_birth_date,
    auth.uid(),
    now(),
    case when reviewed_birth_date > (current_date - interval '18 years')::date then now() else null end,
    null
  )
  on conflict (user_id) do update
    set verified_birth_date = excluded.verified_birth_date,
        verified_by = excluded.verified_by,
        verified_at = excluded.verified_at,
        guardian_verified_at = excluded.guardian_verified_at,
        revoked_at = null;

  insert into public.audit_log(actor_id, action, resource_type, resource_id, details)
  values (
    auth.uid(),
    'age_review_recorded',
    'age_verification',
    target_user,
    jsonb_build_object(
      'previous_birth_date', existing_birth_date,
      'verified_birth_date', reviewed_birth_date,
      'guardian_checked', guardian_checked
    )
  );
end;
$$;

revoke all on function public.owner_record_age_review(uuid, date, boolean) from public, anon;
grant execute on function public.owner_record_age_review(uuid, date, boolean) to authenticated;

commit;

-- ===== supabase/migrations/202612200009_reception_freeze_visibility.sql =====
-- Reception must be able to see approved freezes so the check-in UI does not
-- offer a check-in that the server-side RPC will reject.
begin;

drop policy if exists freeze_read_reception on public.freeze_requests;
create policy freeze_read_reception on public.freeze_requests
for select to authenticated
using (
  public.current_app_role() = 'reception'::public.app_role
  and status = 'approved'::public.freeze_request_status
);

commit;

-- ===== supabase/migrations/202612200010_notification_admin_access.sql =====
-- Make the owner web notification module consistent with the schema it calls.
-- It reads/writes priority and uses status/retry RPCs that were missing.
begin;

alter table public.notification_outbox
  add column if not exists priority text not null default 'normal';

alter table public.notification_outbox
  drop constraint if exists notification_outbox_priority_valid;
alter table public.notification_outbox
  add constraint notification_outbox_priority_valid
  check (priority in ('normal', 'urgent'));

-- Owner-only writes are allowed for manual notifications. Recipient reads stay
-- governed by notification_outbox_recipient_read and notification_due_guard.
drop policy if exists notification_outbox_owner_manage on public.notification_outbox;
create policy notification_outbox_owner_manage on public.notification_outbox
for all to authenticated
using (public.is_owner())
with check (public.is_owner());

grant insert, update, delete on public.notification_outbox to authenticated;

drop function if exists public.owner_notification_status(uuid[]);

create function public.owner_notification_status(ids uuid[])
returns table(
  notification_id uuid,
  accepted bigint,
  exhausted bigint,
  pending bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.is_owner() then
    raise exception 'Owner role required' using errcode = '42501';
  end if;

  -- Delivery telemetry is not implemented yet; unsent rows are queued.
  return query
  select n.id,
         0::bigint as accepted,
         0::bigint as exhausted,
         case when n.sent_at is null then 1::bigint else 0::bigint end as pending
  from public.notification_outbox n
  where n.id = any(ids);
end;
$$;

revoke all on function public.owner_notification_status(uuid[]) from public, anon;
grant execute on function public.owner_notification_status(uuid[]) to authenticated;

create or replace function public.owner_retry_notice(p_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  affected integer;
begin
  if auth.uid() is null or not public.is_owner() then
    raise exception 'Owner role required' using errcode = '42501';
  end if;

  update public.notification_outbox
  set scheduled_at = now(), sent_at = null
  where id = p_id and read_at is null;
  get diagnostics affected = row_count;
  return affected;
end;
$$;

revoke all on function public.owner_retry_notice(uuid) from public, anon;
grant execute on function public.owner_retry_notice(uuid) to authenticated;

commit;

-- ===== supabase/migrations/202612200011_push_device_registration_rpcs.sql =====
-- Push token registration must survive a device changing accounts. A direct
-- upsert cannot update another user's token row under RLS, leaving the new
-- account permanently unable to register the same device.
begin;

create or replace function public.register_push_device(
  target_token text,
  target_platform text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := (select auth.uid());
begin
  if actor is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if target_token is null or length(target_token) not between 20 and 4096 then
    raise exception 'Invalid push token' using errcode = '22023';
  end if;
  if target_platform is null or target_platform not in ('android', 'ios') then
    raise exception 'Invalid push platform' using errcode = '22023';
  end if;
  if not exists (select 1 from public.profiles p where p.id = actor) then
    raise exception 'Profile required' using errcode = '42501';
  end if;

  delete from public.push_devices
  where token = target_token and user_id <> actor;

  insert into public.push_devices(user_id, token, platform, updated_at)
  values (actor, target_token, target_platform, now())
  on conflict (token) do update
    set user_id = excluded.user_id,
        platform = excluded.platform,
        updated_at = now();
end;
$$;

create or replace function public.unregister_push_device(target_token text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := (select auth.uid());
begin
  if actor is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if target_token is null then
    return;
  end if;

  delete from public.push_devices
  where token = target_token and user_id = actor;
end;
$$;

revoke all on function public.register_push_device(text, text) from public, anon;
revoke all on function public.unregister_push_device(text) from public, anon;
grant execute on function public.register_push_device(text, text) to authenticated;
grant execute on function public.unregister_push_device(text) to authenticated;

-- Push device writes now go through the audited RPC boundary; clients retain
-- only SELECT for their own rows.
revoke insert, update, delete on public.push_devices from authenticated, anon;
grant select on public.push_devices to authenticated;

commit;

-- ===== supabase/migrations/202612200012_notification_status_sent.sql =====
-- The notification UI needs to distinguish queued rows from rows the worker has
-- already dispatched. Delivery telemetry is still not persisted, but sent_at is
-- the authoritative signal that the outbox worker processed the row.
begin;

drop function if exists public.owner_notification_status(uuid[]);

create function public.owner_notification_status(ids uuid[])
returns table(
  notification_id uuid,
  accepted bigint,
  exhausted bigint,
  pending bigint,
  sent boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.is_owner() then
    raise exception 'Owner role required' using errcode = '42501';
  end if;

  return query
  select n.id,
         0::bigint as accepted,
         0::bigint as exhausted,
         case when n.sent_at is null then 1::bigint else 0::bigint end as pending,
         n.sent_at is not null as sent
  from public.notification_outbox n
  where n.id = any(ids);
end;
$$;

revoke all on function public.owner_notification_status(uuid[]) from public, anon;
grant execute on function public.owner_notification_status(uuid[]) to authenticated;

commit;

