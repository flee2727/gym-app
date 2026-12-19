begin;
create or replace function public.erase_my_optional_health_data() returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); b integer; m integer; w integer; n integer; a integer;
begin
if u is null or public.current_app_role() is distinct from 'member'::public.app_role then raise exception 'Member role required' using errcode='42501'; end if;
perform public.withdraw_health_consent();
delete from public.ai_rules where member_id=u; get diagnostics a=row_count;
delete from public.body_metrics where member_id=u; get diagnostics b=row_count;
delete from public.meals where member_id=u; get diagnostics m=row_count;
delete from public.water_logs where member_id=u; get diagnostics w=row_count;
delete from public.nutrition_plans where member_id=u; get diagnostics n=row_count;
insert into public.audit_log(actor_id,action,resource_type,resource_id,details) values(u,'erase_optional_health_data','health_forms',u,jsonb_build_object('body_metrics',b,'meals',m,'water_logs',w,'nutrition_plans',n,'ai_rules',a));
return jsonb_build_object('body_metrics',b,'meals',m,'water_logs',w,'nutrition_plans',n,'ai_rules',a);
end $$;
revoke all on function public.erase_my_optional_health_data() from public,anon;
grant execute on function public.erase_my_optional_health_data() to authenticated;
create policy ai_rules_current_consent on public.ai_rules as restrictive for all to authenticated using (public.has_current_health_consent(member_id)) with check (public.has_current_health_consent(member_id));
commit;