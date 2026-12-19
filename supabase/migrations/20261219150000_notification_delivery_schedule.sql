-- Recipient-scoped notification updates and automatic membership reminders.
begin;

do $$
begin
  if not exists (
    select 1 from pg_class where oid='public.notification_outbox'::regclass
    and relrowsecurity
  ) or has_table_privilege('anon','public.notification_outbox','SELECT') then
    raise exception 'Notification privacy prerequisite failed';
  end if;
  if exists(select 1 from pg_publication where pubname='supabase_realtime')
    and not exists(select 1 from pg_publication_tables where pubname='supabase_realtime'
      and schemaname='public' and tablename='notification_outbox') then
    alter publication supabase_realtime add table public.notification_outbox;
  end if;
end $$;

-- Supabase hosted Postgres supports the pg_cron extension.
create extension if not exists pg_cron;
select cron.schedule('gym-membership-reminders', '*/15 * * * *',
  'select public.enqueue_membership_reminders();');
commit;
