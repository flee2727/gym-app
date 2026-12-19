begin;
-- Existing undated workout plans keep their creation date as the start.
update public.workout_programs set starts_on=(created_at at time zone 'Europe/Istanbul')::date where starts_on is null;
alter table public.workout_programs alter column starts_on set default ((now() at time zone 'Europe/Istanbul')::date);
alter table public.workout_programs alter column starts_on set not null;
alter table public.workout_programs add column ends_on date generated always as ((starts_on+interval '1 month')::date - 1) stored;

-- Nutrition plans previously allowed indefinite dates. Preserve explicit
-- historical end dates; new plans always have one calendar month's duration.
update public.nutrition_plans set ends_on=(starts_on+interval '1 month')::date - 1 where ends_on is null;
alter table public.nutrition_plans alter column starts_on set default ((now() at time zone 'Europe/Istanbul')::date);
alter table public.nutrition_plans alter column ends_on set not null;
create function public.set_monthly_nutrition_end()
returns trigger language plpgsql security invoker set search_path='' as $$
begin
  new.ends_on := (new.starts_on+interval '1 month')::date - 1;
  return new;
end;
$$;
revoke all on function public.set_monthly_nutrition_end() from public, anon, authenticated;
create trigger nutrition_monthly_end before insert or update of starts_on,ends_on on public.nutrition_plans
for each row execute function public.set_monthly_nutrition_end();

-- Independent personal logs remain allowed. Assigned-plan logs must belong
-- to the caller's own current program, with the matching exercise ID.
drop policy workout_logs_member_insert on public.workout_logs;
create policy workout_logs_member_insert on public.workout_logs for insert to authenticated with check (
  member_id=(select auth.uid()) and (
    workout_item_id is null or exists (
      select 1 from public.workout_items i
      join public.workout_days d on d.id=i.day_id
      join public.workout_programs p on p.id=d.program_id
      where i.id=workout_item_id and i.exercise_id=workout_logs.exercise_id
        and p.member_id=(select auth.uid()) and p.active
        and (now() at time zone 'Europe/Istanbul')::date between p.starts_on and p.ends_on
    )
  )
);
commit;
