begin;
create policy notification_due_guard on public.notification_outbox as restrictive for select to authenticated using (public.is_owner() or scheduled_at<=now());
create or replace function public.member_mark_notification_read(target_notification uuid) returns void language plpgsql security definer set search_path='' as $$ begin
if auth.uid() is null then raise exception 'Authentication required' using errcode='28000'; end if;
update public.notification_outbox set read_at=coalesce(read_at,now()) where id=target_notification and recipient_id=auth.uid() and scheduled_at<=now();
if not found then raise exception 'Notification not found' using errcode='P0002'; end if;
end $$;
create table public.retention_review_runs(id bigint generated always as identity primary key, reviewed_at timestamptz not null default now(), candidate_counts jsonb not null);
alter table public.retention_review_runs enable row level security;
revoke all on public.retention_review_runs from public,anon,authenticated;
create function public.preview_retention_candidates() returns void language sql security definer set search_path='' as $$ insert into public.retention_review_runs(candidate_counts) select jsonb_build_object('inactive_devices',(select count(*) from public.push_devices where updated_at<now()-interval '30 days'),'old_notifications',(select count(*) from public.notification_outbox where scheduled_at<now()-interval '90 days'),'old_audit_records',(select count(*) from public.audit_log where created_at<now()-interval '12 months')); $$;
revoke all on function public.preview_retention_candidates() from public,anon,authenticated;
select cron.schedule('h2h-retention-preview','0 3 1 * *','select public.preview_retention_candidates()');
commit;