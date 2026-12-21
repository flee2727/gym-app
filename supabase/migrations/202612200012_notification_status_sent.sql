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
