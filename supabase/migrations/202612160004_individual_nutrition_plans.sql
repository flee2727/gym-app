-- Stage 4: individual dietitian-authored nutrition plans.
begin;

create table public.nutrition_plans (
  id uuid primary key default gen_random_uuid(),
  staff_id uuid not null references public.profiles(id) on delete restrict,
  member_id uuid not null references public.profiles(id) on delete cascade,
  name text not null,
  notes text,
  active boolean not null default true,
  starts_on date not null default current_date,
  ends_on date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_on is null or ends_on >= starts_on)
);
create index nutrition_plans_member_idx on public.nutrition_plans(member_id, active, starts_on desc);

create table public.nutrition_plan_items (
  id uuid primary key default gen_random_uuid(),
  plan_id uuid not null references public.nutrition_plans(id) on delete cascade,
  meal_type text not null check (meal_type in ('breakfast','lunch','dinner','snack')),
  title text not null,
  description text not null,
  calories numeric(8,2),
  protein_g numeric(8,2),
  carbs_g numeric(8,2),
  fat_g numeric(8,2),
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger nutrition_plans_set_updated_at before update on public.nutrition_plans
for each row execute function public.set_updated_at();
create trigger nutrition_plan_items_set_updated_at before update on public.nutrition_plan_items
for each row execute function public.set_updated_at();

alter table public.nutrition_plans enable row level security;
alter table public.nutrition_plan_items enable row level security;

create policy nutrition_plans_read_related on public.nutrition_plans
for select to authenticated using (
  member_id = (select auth.uid())
  or (staff_id = (select auth.uid()) and public.has_active_assignment(member_id, array['dietitian']::public.app_role[]))
);
create policy nutrition_plans_dietitian_manage on public.nutrition_plans
for all to authenticated using (
  staff_id = (select auth.uid()) and public.has_active_assignment(member_id, array['dietitian']::public.app_role[])
) with check (
  staff_id = (select auth.uid()) and public.has_active_assignment(member_id, array['dietitian']::public.app_role[])
);

create policy nutrition_plan_items_read_related on public.nutrition_plan_items
for select to authenticated using (
  exists (select 1 from public.nutrition_plans p where p.id = plan_id and (
    p.member_id = (select auth.uid())
    or (p.staff_id = (select auth.uid()) and public.has_active_assignment(p.member_id, array['dietitian']::public.app_role[]))
  ))
);
create policy nutrition_plan_items_dietitian_manage on public.nutrition_plan_items
for all to authenticated using (
  exists (select 1 from public.nutrition_plans p where p.id = plan_id and p.staff_id = (select auth.uid())
    and public.has_active_assignment(p.member_id, array['dietitian']::public.app_role[]))
) with check (
  exists (select 1 from public.nutrition_plans p where p.id = plan_id and p.staff_id = (select auth.uid())
    and public.has_active_assignment(p.member_id, array['dietitian']::public.app_role[]))
);

commit;
