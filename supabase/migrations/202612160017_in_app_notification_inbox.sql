-- Stage 17: in-app notification inbox and recipient-only read receipts.
begin;

alter table public.notification_outbox
  add column if not exists read_at timestamptz;

create or replace function public.member_mark_notification_read(target_notification uuid)
returns void
language plpgsql
security definer
set search_path=''
as $$
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required' using errcode='28000';
  end if;
  update public.notification_outbox
     set read_at=coalesce(read_at,now())
   where id=target_notification
     and recipient_id=(select auth.uid());
  if not found then
    raise exception 'Notification not found' using errcode='P0002';
  end if;
end;
$$;

revoke all on function public.member_mark_notification_read(uuid) from public;
grant execute on function public.member_mark_notification_read(uuid) to authenticated;

commit;
