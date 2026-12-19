-- Member-side PT eligibility is not staff-side has_active_assignment().
-- The caller may only inspect their own assignment rows through existing RLS.
create function public.member_has_active_pt()
returns boolean language sql stable security invoker set search_path = '' as $$
  select public.current_app_role() = 'member'::public.app_role
    and exists (select 1 from public.pt_assignments a
      where a.member_id = (select auth.uid()) and a.staff_role = 'pt'::public.app_role
        and a.active and a.starts_on <= current_date
        and (a.ends_on is null or a.ends_on >= current_date));
$$;
revoke all on function public.member_has_active_pt() from public, anon;
grant execute on function public.member_has_active_pt() to authenticated;

alter policy meals_read_member_dietitian_owner on public.meals using (
  (member_id = (select auth.uid()) and (select public.member_has_active_pt()))
  or public.is_owner()
  or public.has_active_assignment(member_id, array['dietitian','pt']::public.app_role[]));
alter policy meals_member_insert on public.meals with check (
  member_id = (select auth.uid()) and (select public.member_has_active_pt()));
alter policy meals_member_update on public.meals using (
  member_id = (select auth.uid()) and (select public.member_has_active_pt())) with check (
  member_id = (select auth.uid()) and (select public.member_has_active_pt()));
alter policy water_logs_read_related on public.water_logs using (
  (member_id = (select auth.uid()) and (select public.member_has_active_pt()))
  or public.is_owner() or public.has_active_assignment(member_id));
alter policy water_logs_member_write on public.water_logs with check (
  member_id = (select auth.uid()) and (select public.member_has_active_pt()));
alter policy meal_analyses_read_related on public.meal_analyses using (
  exists (select 1 from public.meals m where m.id = meal_id and (
    (m.member_id = (select auth.uid()) and (select public.member_has_active_pt()))
    or public.is_owner() or public.has_active_assignment(m.member_id, array['dietitian','pt']::public.app_role[]))));
grant select, insert, update on public.meals to authenticated;
grant select, insert on public.water_logs to authenticated;
