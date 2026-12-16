-- Dietitians may author individual plans for any member; meal and health records remain assignment-scoped.
begin;

drop policy if exists nutrition_plans_read_related on public.nutrition_plans;
create policy nutrition_plans_read_related
on public.nutrition_plans for select to authenticated
using (
  member_id = (select auth.uid())
  or (
    staff_id = (select auth.uid())
    and public.current_app_role() = 'dietitian'::public.app_role
  )
  or public.is_owner()
);

drop policy if exists nutrition_plans_dietitian_manage on public.nutrition_plans;
create policy nutrition_plans_dietitian_manage
on public.nutrition_plans for all to authenticated
using (
  staff_id = (select auth.uid())
  and public.current_app_role() = 'dietitian'::public.app_role
  and exists (select 1 from public.profiles m
    where m.id = member_id and m.role = 'member'::public.app_role)
)
with check (
  staff_id = (select auth.uid())
  and public.current_app_role() = 'dietitian'::public.app_role
  and exists (select 1 from public.profiles m
    where m.id = member_id and m.role = 'member'::public.app_role)
);

drop policy if exists nutrition_plan_items_read_related on public.nutrition_plan_items;
create policy nutrition_plan_items_read_related
on public.nutrition_plan_items for select to authenticated
using (
  exists (select 1 from public.nutrition_plans p where p.id = plan_id and (
    p.member_id = (select auth.uid())
    or (p.staff_id = (select auth.uid())
      and public.current_app_role() = 'dietitian'::public.app_role)
    or public.is_owner()
  ))
);

drop policy if exists nutrition_plan_items_dietitian_manage on public.nutrition_plan_items;
create policy nutrition_plan_items_dietitian_manage
on public.nutrition_plan_items for all to authenticated
using (
  exists (select 1 from public.nutrition_plans p where p.id = plan_id
    and p.staff_id = (select auth.uid())
    and public.current_app_role() = 'dietitian'::public.app_role)
)
with check (
  exists (select 1 from public.nutrition_plans p where p.id = plan_id
    and p.staff_id = (select auth.uid())
    and public.current_app_role() = 'dietitian'::public.app_role)
);

commit;
