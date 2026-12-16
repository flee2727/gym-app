-- Stage 2 foundation: workout and nutrition data for PT and dietitian workflows.
begin;

create table public.exercises (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  muscle_group text not null,
  instructions text,
  video_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.workout_programs (
  id uuid primary key default gen_random_uuid(),
  pt_id uuid not null references public.profiles(id) on delete restrict,
  member_id uuid not null references public.profiles(id) on delete cascade,
  name text not null,
  active boolean not null default true,
  starts_on date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index workout_programs_member_idx on public.workout_programs(member_id, active);

create table public.workout_days (
  id uuid primary key default gen_random_uuid(),
  program_id uuid not null references public.workout_programs(id) on delete cascade,
  day_number integer not null check (day_number between 1 and 7),
  title text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(program_id, day_number)
);

create table public.workout_items (
  id uuid primary key default gen_random_uuid(),
  day_id uuid not null references public.workout_days(id) on delete cascade,
  exercise_id uuid not null references public.exercises(id) on delete restrict,
  target_sets integer not null check (target_sets between 1 and 20),
  target_reps text not null,
  target_weight numeric(7,2),
  notes text,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.workout_logs (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references public.profiles(id) on delete cascade,
  workout_item_id uuid references public.workout_items(id) on delete set null,
  exercise_id uuid not null references public.exercises(id) on delete restrict,
  set_number integer not null check (set_number > 0),
  reps integer not null check (reps >= 0),
  weight numeric(7,2) not null default 0 check (weight >= 0),
  performed_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.meals (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references public.profiles(id) on delete cascade,
  meal_type text not null check (meal_type in ('breakfast','lunch','dinner','snack')),
  description text not null,
  eaten_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.meal_analyses (
  id uuid primary key default gen_random_uuid(),
  meal_id uuid not null unique references public.meals(id) on delete cascade,
  calories numeric(8,2),
  protein_g numeric(8,2),
  carbs_g numeric(8,2),
  fat_g numeric(8,2),
  ai_comment text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.water_logs (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references public.profiles(id) on delete cascade,
  amount_ml integer not null check (amount_ml between 1 and 5000),
  logged_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.ai_rules (
  id uuid primary key default gen_random_uuid(),
  staff_id uuid not null references public.profiles(id) on delete cascade,
  member_id uuid not null references public.profiles(id) on delete cascade,
  target_calories integer,
  restrictions text,
  comment_tone text not null default 'supportive',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(staff_id, member_id)
);

do $$
declare t text;
begin
  foreach t in array array['exercises','workout_programs','workout_days','workout_items','workout_logs','meals','meal_analyses','water_logs','ai_rules'] loop
    execute format('create trigger %I before update on public.%I for each row execute function public.set_updated_at()', t || '_set_updated_at', t);
  end loop;
end;
$$;

alter table public.exercises enable row level security;
alter table public.workout_programs enable row level security;
alter table public.workout_days enable row level security;
alter table public.workout_items enable row level security;
alter table public.workout_logs enable row level security;
alter table public.meals enable row level security;
alter table public.meal_analyses enable row level security;
alter table public.water_logs enable row level security;
alter table public.ai_rules enable row level security;

create policy exercises_read_authenticated on public.exercises
for select to authenticated using (true);
create policy exercises_owner_manage on public.exercises
for all to authenticated using (public.is_owner()) with check (public.is_owner());

create policy workout_programs_read_related on public.workout_programs
for select to authenticated using (
  member_id = (select auth.uid()) or pt_id = (select auth.uid())
  or public.is_owner() or public.has_active_assignment(member_id, array['pt']::public.app_role[])
);
create policy workout_programs_pt_manage on public.workout_programs
for all to authenticated using (
  pt_id = (select auth.uid()) and public.has_active_assignment(member_id, array['pt']::public.app_role[])
) with check (
  pt_id = (select auth.uid()) and public.has_active_assignment(member_id, array['pt']::public.app_role[])
);

create policy workout_days_read_related on public.workout_days
for select to authenticated using (
  exists (select 1 from public.workout_programs p where p.id = program_id and (
    p.member_id = (select auth.uid()) or p.pt_id = (select auth.uid()) or public.is_owner()
    or public.has_active_assignment(p.member_id, array['pt']::public.app_role[])
  ))
);
create policy workout_days_pt_manage on public.workout_days
for all to authenticated using (
  exists (select 1 from public.workout_programs p where p.id = program_id and p.pt_id = (select auth.uid())
    and public.has_active_assignment(p.member_id, array['pt']::public.app_role[]))
) with check (
  exists (select 1 from public.workout_programs p where p.id = program_id and p.pt_id = (select auth.uid())
    and public.has_active_assignment(p.member_id, array['pt']::public.app_role[]))
);

create policy workout_items_read_related on public.workout_items
for select to authenticated using (
  exists (select 1 from public.workout_days d join public.workout_programs p on p.id = d.program_id
    where d.id = day_id and (p.member_id = (select auth.uid()) or p.pt_id = (select auth.uid())
    or public.is_owner() or public.has_active_assignment(p.member_id, array['pt']::public.app_role[])))
);
create policy workout_items_pt_manage on public.workout_items
for all to authenticated using (
  exists (select 1 from public.workout_days d join public.workout_programs p on p.id = d.program_id
    where d.id = day_id and p.pt_id = (select auth.uid())
    and public.has_active_assignment(p.member_id, array['pt']::public.app_role[]))
) with check (
  exists (select 1 from public.workout_days d join public.workout_programs p on p.id = d.program_id
    where d.id = day_id and p.pt_id = (select auth.uid())
    and public.has_active_assignment(p.member_id, array['pt']::public.app_role[]))
);

create policy workout_logs_read_related on public.workout_logs
for select to authenticated using (
  member_id = (select auth.uid()) or public.is_owner()
  or public.has_active_assignment(member_id, array['pt']::public.app_role[])
);
create policy workout_logs_member_insert on public.workout_logs
for insert to authenticated with check (member_id = (select auth.uid()));

create policy meals_read_member_dietitian_owner on public.meals
for select to authenticated using (
  member_id = (select auth.uid()) or public.is_owner()
  or public.has_active_assignment(member_id, array['dietitian']::public.app_role[])
  or public.has_active_assignment(member_id, array['pt']::public.app_role[])
);
create policy meals_member_insert on public.meals
for insert to authenticated with check (member_id = (select auth.uid()));
create policy meals_member_update on public.meals
for update to authenticated using (member_id = (select auth.uid()))
with check (member_id = (select auth.uid()));

create policy meal_analyses_read_related on public.meal_analyses
for select to authenticated using (
  exists (select 1 from public.meals m where m.id = meal_id and (
    m.member_id = (select auth.uid()) or public.is_owner()
    or public.has_active_assignment(m.member_id, array['dietitian']::public.app_role[])
    or public.has_active_assignment(m.member_id, array['pt']::public.app_role[])))
);
create policy water_logs_read_related on public.water_logs
for select to authenticated using (
  member_id = (select auth.uid()) or public.is_owner()
  or public.has_active_assignment(member_id)
);
create policy water_logs_member_write on public.water_logs
for insert to authenticated with check (member_id = (select auth.uid()));

create policy ai_rules_staff_read_write on public.ai_rules
for all to authenticated using (
  staff_id = (select auth.uid()) and (
    public.has_active_assignment(member_id, array['pt','dietitian']::public.app_role[])
  )
) with check (
  staff_id = (select auth.uid()) and (
    public.has_active_assignment(member_id, array['pt','dietitian']::public.app_role[])
  )
);

commit;
