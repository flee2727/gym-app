-- Assert notification delivery infrastructure without inserting member data.
do $$
begin
  if not exists(select 1 from pg_class where oid='public.notification_outbox'::regclass and relrowsecurity)
    or has_table_privilege('anon','public.notification_outbox','SELECT')
    or has_function_privilege('authenticated','public.enqueue_membership_reminders()','EXECUTE')
    or has_function_privilege('anon','public.enqueue_membership_reminders()','EXECUTE') then
    raise exception 'Notification privacy boundary failed';
  end if;
  if exists(select 1 from pg_publication where pubname='supabase_realtime')
    and not exists(select 1 from pg_publication_tables where pubname='supabase_realtime'
        and schemaname='public' and tablename='notification_outbox') then
    raise exception 'Notification realtime not enabled';
  end if;
  if not exists(select 1 from cron.job where jobname='gym-membership-reminders'
    and active and schedule='*/15 * * * *'
    and command='select public.enqueue_membership_reminders();') then
    raise exception 'Membership reminder cron missing';
  end if;
end $$;
