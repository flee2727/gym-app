-- Let authorized dietitians assign plans to any member in the gym.
-- The staff role is verified server-side; private meal/health records remain scoped.
begin;

create or replace function public.create_individual_nutrition_plan(
  target_member uuid,
  plan_name text,
  plan_notes text,
  plan_items jsonb
) returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  new_plan_id uuid;
  next_version integer;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if public.current_app_role() is distinct from 'dietitian'::public.app_role then
    raise exception 'Dietitian role required' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.profiles p
    where p.id = target_member and p.role = 'member'::public.app_role
  ) then
    raise exception 'Target member account required' using errcode = '42501';
  end if;
  if nullif(trim(plan_name), '') is null or plan_items is null
    or jsonb_typeof(plan_items) is distinct from 'array'
    or jsonb_array_length(plan_items) = 0
    or jsonb_array_length(plan_items) > 40 then
    raise exception 'Plan name and one to forty meal items are required';
  end if;

  select coalesce(max(p.version_number), 0) + 1 into next_version
  from public.nutrition_plans p where p.member_id = target_member;

  update public.nutrition_plans
    set active = false, replaced_at = now()
    where member_id = target_member and active = true;

  insert into public.nutrition_plans(staff_id, member_id, name, notes, active, version_number)
    values ((select auth.uid()), target_member, trim(plan_name), nullif(trim(plan_notes), ''), true, next_version)
    returning id into new_plan_id;

  insert into public.nutrition_plan_items(
    plan_id, meal_type, title, description, calories, protein_g, carbs_g, fat_g, sort_order
  )
  select new_plan_id,
    item->>'meal_type',
    item->>'title',
    item->>'description',
    nullif(item->>'calories', '')::numeric,
    nullif(item->>'protein_g', '')::numeric,
    nullif(item->>'carbs_g', '')::numeric,
    nullif(item->>'fat_g', '')::numeric,
    coalesce((item->>'sort_order')::integer, 0)
  from jsonb_array_elements(plan_items) item;

  return new_plan_id;
end;
$$;

revoke all on function public.create_individual_nutrition_plan(uuid, text, text, jsonb) from public, anon;
grant execute on function public.create_individual_nutrition_plan(uuid, text, text, jsonb) to authenticated;

commit;
