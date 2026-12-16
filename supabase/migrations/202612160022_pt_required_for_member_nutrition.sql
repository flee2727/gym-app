-- Restrict the member-facing nutrition area to members with an active PT assignment.
-- Staff access remains scoped by the existing assignment helpers; RLS stays enabled.
begin;

drop policy if exists meals_read_member_dietitian_owner on public.meals;
create policy meals_read_member_dietitian_owner on public.meals
for select to authenticated using (
  (member_id = (select auth.uid())
    and public.has_active_assignment(member_id, array['pt']::public.app_role[]))
  or public.is_owner()
  or public.has_active_assignment(member_id, array['dietitian','pt']::public.app_role[])
);

drop policy if exists meals_member_insert on public.meals;
create policy meals_member_insert on public.meals
for insert to authenticated with check (
  member_id = (select auth.uid())
  and public.has_active_assignment(member_id, array['pt']::public.app_role[])
);

drop policy if exists meals_member_update on public.meals;
create policy meals_member_update on public.meals
for update to authenticated using (
  member_id = (select auth.uid())
  and public.has_active_assignment(member_id, array['pt']::public.app_role[])
) with check (
  member_id = (select auth.uid())
  and public.has_active_assignment(member_id, array['pt']::public.app_role[])
);

drop policy if exists water_logs_read_related on public.water_logs;
create policy water_logs_read_related on public.water_logs
for select to authenticated using (
  (member_id = (select auth.uid())
    and public.has_active_assignment(member_id, array['pt']::public.app_role[]))
  or public.is_owner()
  or public.has_active_assignment(member_id)
);

drop policy if exists water_logs_member_write on public.water_logs;
create policy water_logs_member_write on public.water_logs
for insert to authenticated with check (
  member_id = (select auth.uid())
  and public.has_active_assignment(member_id, array['pt']::public.app_role[])
);

drop policy if exists nutrition_plans_read_related on public.nutrition_plans;
create policy nutrition_plans_read_related on public.nutrition_plans
for select to authenticated using (
  (member_id = (select auth.uid())
    and public.has_active_assignment(member_id, array['pt']::public.app_role[]))
  or (staff_id = (select auth.uid())
    and public.has_active_assignment(member_id, array['dietitian']::public.app_role[]))
  or public.is_owner()
);

drop policy if exists nutrition_plan_items_read_related on public.nutrition_plan_items;
create policy nutrition_plan_items_read_related on public.nutrition_plan_items
for select to authenticated using (
  exists (
    select 1 from public.nutrition_plans p
    where p.id = plan_id and (
      (p.member_id = (select auth.uid())
        and public.has_active_assignment(p.member_id, array['pt']::public.app_role[]))
      or (p.staff_id = (select auth.uid())
        and public.has_active_assignment(p.member_id, array['dietitian']::public.app_role[]))
      or public.is_owner()
    )
  )
);

drop policy if exists meal_analyses_read_related on public.meal_analyses;
create policy meal_analyses_read_related on public.meal_analyses
for select to authenticated using (
  exists (
    select 1 from public.meals m
    where m.id = meal_id and (
      (m.member_id = (select auth.uid())
        and public.has_active_assignment(m.member_id, array['pt']::public.app_role[]))
      or public.is_owner()
      or public.has_active_assignment(m.member_id, array['dietitian','pt']::public.app_role[])
    )
  )
);

commit;
