begin;

grant select on public.meals, public.water_logs to authenticated;
grant insert (member_id, meal_type, description) on public.meals to authenticated;
grant insert (member_id, amount_ml) on public.water_logs to authenticated;

create function public.accept_member_nutrition_consent()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  member uuid := auth.uid();
begin
  if member is null or public.current_app_role() is distinct from 'member'::public.app_role then
    raise exception 'Member role required' using errcode = '42501';
  end if;

  perform 1 from public.profiles where id = member for update;

  if not public.member_has_active_pt(member) then
    raise exception 'Active PT assignment required' using errcode = '42501';
  end if;

  if not public.has_current_health_consent(member) then
    insert into public.consents(member_id, consent_kind, version, accepted, accepted_at)
      values(member, 'health_data', 'v1.1', true, now());
    insert into public.audit_log(actor_id, action, resource_type, resource_id)
      values(member, 'accept_nutrition_consent', 'consents', member);
  end if;
end;
$$;

revoke all on function public.accept_member_nutrition_consent() from public, anon;
grant execute on function public.accept_member_nutrition_consent() to authenticated;

commit;
