begin;
revoke all on public.audit_log from public,anon,authenticated;
grant select on public.audit_log to authenticated;

create schema if not exists h2h_audit_private;
revoke all on schema h2h_audit_private from public,anon,authenticated;
create function h2h_audit_private.log_admin_change()
returns trigger language plpgsql security definer set search_path='' as $$
declare
  target_id uuid;
  event_action text := lower(tg_op);
begin
  target_id := case when tg_op='DELETE' then old.id else new.id end;
  if tg_table_name='staff_applications' and tg_op='UPDATE' then
    event_action := 'review_' || new.status;
  end if;
  insert into public.audit_log(actor_id,action,resource_type,resource_id)
    values ((select auth.uid()),event_action,tg_table_name,target_id);
  if tg_op='DELETE' then return old; else return new; end if;
end;
$$;
revoke all on function h2h_audit_private.log_admin_change() from public,anon,authenticated;
create trigger audit_announcement_change after insert or update or delete on public.announcements
for each row execute function h2h_audit_private.log_admin_change();
create trigger audit_shift_change after insert or update or delete on public.staff_shifts
for each row execute function h2h_audit_private.log_admin_change();
create trigger audit_staff_application_review after update of status on public.staff_applications
for each row execute function h2h_audit_private.log_admin_change();
commit;
