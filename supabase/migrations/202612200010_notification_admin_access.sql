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
