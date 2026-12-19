begin;
create function public.purge_inactive_push_devices() returns bigint language plpgsql security definer set search_path='' as $$ declare n bigint; begin delete from public.push_devices where updated_at<now()-interval '30 days'; get diagnostics n=row_count; return n; end $$;
revoke all on function public.purge_inactive_push_devices() from public,anon,authenticated;
select cron.schedule('h2h-inactive-device-cleanup','30 3 * * *','select public.purge_inactive_push_devices()');
commit;