begin;
CREATE OR REPLACE FUNCTION public.has_current_health_consent(target_member uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
select case when auth.uid() is not null and (auth.uid()=target_member or public.is_owner() or public.has_active_assignment(target_member)) then coalesce((select c.accepted from public.consents c where c.member_id=target_member and c.consent_kind='health_data' and c.version='v1.1' order by c.created_at desc,c.accepted asc,c.id desc limit 1),false) else false end
$function$
;

CREATE OR REPLACE FUNCTION public.owner_get_health_form(target_member uuid)
 RETURNS SETOF health_forms
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ begin
if not coalesce(public.is_owner(),false) then raise exception 'Owner role required' using errcode='42501'; end if;
if not public.has_current_health_consent(target_member) then return; end if;
insert into public.audit_log(actor_id,action,resource_type,resource_id) select auth.uid(),'read','health_forms',h.id from public.health_forms h where h.member_id=target_member;
return query select h.* from public.health_forms h where h.member_id=target_member;
end $function$
;

CREATE OR REPLACE FUNCTION public.withdraw_health_consent()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ declare u uuid:=auth.uid(); begin
if u is null or public.current_app_role() is distinct from 'member'::public.app_role then raise exception 'Member role required' using errcode='42501'; end if;
insert into public.consents(member_id,consent_kind,version,accepted,accepted_at) values(u,'health_data','v1.1',false,null);
update public.health_forms set answers=jsonb_build_object('sport_history',answers->'sport_history','health_data_shared',false,'intake_version',2),risk_level='unknown' where member_id=u;
insert into public.audit_log(actor_id,action,resource_type,resource_id) values(u,'withdraw_consent','health_forms',u);
end $function$
;
revoke all on function public.has_current_health_consent(uuid),public.withdraw_health_consent() from public,anon;
grant execute on function public.has_current_health_consent(uuid),public.withdraw_health_consent() to authenticated;
drop policy if exists health_forms_select_member_assigned_staff on public.health_forms;
create policy health_forms_select_member_assigned_staff on public.health_forms for select to authenticated using (member_id=auth.uid() or (public.has_active_assignment(member_id) and public.has_current_health_consent(member_id)));
drop policy if exists health_forms_update_member_assigned_staff on public.health_forms;
drop policy if exists health_forms_insert_member on public.health_forms;
revoke insert,update,delete on public.health_forms from authenticated,anon;
drop policy if exists consents_owner_manage on public.consents;
revoke insert,update,delete on public.consents from authenticated,anon;
commit;