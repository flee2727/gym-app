-- Stage 5: PT progress measurements and versioned nutrition-plan history.
begin;

alter table public.nutrition_plans
  add column version_number integer not null default 1 check (version_number > 0),
  add column replaced_at timestamptz;

create index nutrition_plans_history_idx
  on public.nutrition_plans(member_id, created_at desc);

create table public.body_metrics (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references public.profiles(id) on delete cascade,
  recorded_by uuid not null references public.profiles(id) on delete restrict,
  recorded_at timestamptz not null default now(),
  weight_kg numeric(6,2) check (weight_kg is null or weight_kg between 20 and 500),
  body_fat_percent numeric(5,2) check (body_fat_percent is null or body_fat_percent between 1 and 75),
  waist_cm numeric(6,2) check (waist_cm is null or waist_cm between 20 and 300),
  chest_cm numeric(6,2) check (chest_cm is null or chest_cm between 20 and 300),
  arm_cm numeric(6,2) check (arm_cm is null or arm_cm between 5 and 150),
  thigh_cm numeric(6,2) check (thigh_cm is null or thigh_cm between 10 and 200),
  note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint body_metrics_has_measurement check (
    weight_kg is not null or body_fat_percent is not null or waist_cm is not null
    or chest_cm is not null or arm_cm is not null or thigh_cm is not null
  )
);
create index body_metrics_member_date_idx on public.body_metrics(member_id, recorded_at desc);
create trigger body_metrics_set_updated_at before update on public.body_metrics
for each row execute function public.set_updated_at();

alter table public.body_metrics enable row level security;

create policy body_metrics_read_member_or_assigned_pt on public.body_metrics
for select to authenticated using (
  member_id = (select auth.uid())
  or (recorded_by = (select auth.uid()) and public.has_active_assignment(member_id, array['pt']::public.app_role[]))
  or public.has_active_assignment(member_id, array['pt']::public.app_role[])
);

create policy body_metrics_member_insert on public.body_metrics
for insert to authenticated with check (
  member_id = (select auth.uid()) and recorded_by = (select auth.uid())
);

create policy body_metrics_pt_insert on public.body_metrics
for insert to authenticated with check (
  recorded_by = (select auth.uid())
  and public.has_active_assignment(member_id, array['pt']::public.app_role[])
);

create policy body_metrics_member_or_pt_update on public.body_metrics
for update to authenticated using (
  (member_id = (select auth.uid()) and recorded_by = (select auth.uid()))
  or (recorded_by = (select auth.uid()) and public.has_active_assignment(member_id, array['pt']::public.app_role[]))
) with check (
  (member_id = (select auth.uid()) and recorded_by = (select auth.uid()))
  or (recorded_by = (select auth.uid()) and public.has_active_assignment(member_id, array['pt']::public.app_role[]))
);

-- Atomic plan versioning: archive the previous active plan and create its replacement
-- together, so a failed item insert cannot leave the member without a current plan.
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
  if not public.has_active_assignment(target_member, array['dietitian']::public.app_role[]) then
    raise exception 'Active dietitian assignment required' using errcode = '42501';
  end if;
  if nullif(trim(plan_name), '') is null or plan_items is null
    or jsonb_typeof(plan_items) is distinct from 'array' or jsonb_array_length(plan_items) = 0 then
    raise exception 'Plan name and at least one meal item are required';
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
revoke all on function public.create_individual_nutrition_plan(uuid, text, text, jsonb) from public;
grant execute on function public.create_individual_nutrition_plan(uuid, text, text, jsonb) to authenticated;

commit;
