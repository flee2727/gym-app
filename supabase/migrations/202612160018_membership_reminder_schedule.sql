-- Stage 18: schedule membership-expiry reminders when pg_cron is available.
begin;

do $$
declare existing_job bigint;
begin
  if exists(select 1 from pg_extension where extname='pg_cron') and to_regclass('cron.job') is not null then
    select jobid into existing_job from cron.job where jobname='gym-membership-reminders' limit 1;
    if existing_job is not null then
      perform cron.unschedule(existing_job);
    end if;
    perform cron.schedule(
      'gym-membership-reminders',
      '*/15 * * * *',
      'select public.enqueue_membership_reminders();'
    );
  else
    raise notice 'pg_cron is not enabled; enable it in Supabase and schedule enqueue_membership_reminders() every 15 minutes.';
  end if;
end;
$$;

commit;
