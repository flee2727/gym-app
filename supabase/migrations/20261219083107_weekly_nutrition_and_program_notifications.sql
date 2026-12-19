begin;
alter table public.nutrition_plan_items add column weekday smallint check(weekday between 1 and 7);

create or replace function public.create_individual_nutrition_plan(target_member uuid,plan_name text,plan_notes text,plan_items jsonb)
returns uuid language plpgsql security definer set search_path='' as $$
declare new_plan_id uuid; next_version integer;
begin
  if (select auth.uid()) is null then raise exception 'Authentication required' using errcode='28000'; end if;
  if public.current_app_role() is distinct from 'dietitian'::public.app_role then raise exception 'Dietitian role required' using errcode='42501'; end if;
  if not exists(select 1 from public.profiles where id=target_member and role='member'::public.app_role) then raise exception 'Target member account required' using errcode='42501'; end if;
  if nullif(trim(plan_name),'') is null or char_length(plan_name)>120 or coalesce(char_length(plan_notes),0)>3000 or plan_items is null
    or jsonb_typeof(plan_items) is distinct from 'array' or jsonb_array_length(plan_items) not between 1 and 40 then raise exception 'Invalid nutrition plan'; end if;
  if exists(select 1 from jsonb_array_elements(plan_items) item where
    nullif(trim(item->>'title'),'') is null or char_length(item->>'title')>120 or nullif(trim(item->>'description'),'') is null or char_length(item->>'description')>2000
    or item->>'meal_type' not in ('breakfast','lunch','dinner','snack')
    or (nullif(item->>'weekday','') is not null and (item->>'weekday')::int not between 1 and 7)) then
    raise exception 'Invalid meal item';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('nutrition-plan:'||target_member::text,0));
  select coalesce(max(version_number),0)+1 into next_version from public.nutrition_plans where member_id=target_member;
  update public.nutrition_plans set active=false,replaced_at=now() where member_id=target_member and active;
  insert into public.nutrition_plans(staff_id,member_id,name,notes,active,version_number)
    values((select auth.uid()),target_member,trim(plan_name),nullif(trim(plan_notes),''),true,next_version) returning id into new_plan_id;
  insert into public.nutrition_plan_items(plan_id,meal_type,title,description,weekday,sort_order)
    select new_plan_id,item->>'meal_type',trim(item->>'title'),trim(item->>'description'),nullif(item->>'weekday','')::smallint,coalesce((item->>'sort_order')::integer,0)
    from jsonb_array_elements(plan_items) item;
  return new_plan_id;
end;
$$;
revoke all on function public.create_individual_nutrition_plan(uuid,text,text,jsonb) from public,anon;
grant execute on function public.create_individual_nutrition_plan(uuid,text,text,jsonb) to authenticated;

create function h2h_audit_private.notify_program_assignment()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  if new.active then
    insert into public.notification_outbox(recipient_id,event_type,title,body,dedupe_key)
    values(new.member_id,case when tg_table_name='workout_programs' then 'workout_program_assigned' else 'nutrition_plan_assigned' end,
      case when tg_table_name='workout_programs' then 'Yeni antrenman programı' else 'Yeni beslenme planı' end,
      'Yeni aylık planını uygulamadan görüntüleyebilirsin.',tg_table_name||':assigned:'||new.id::text)
    on conflict(dedupe_key) do nothing;
  end if;
  return new;
end;
$$;
revoke all on function h2h_audit_private.notify_program_assignment() from public,anon,authenticated;
create trigger notify_workout_program_assignment after insert on public.workout_programs for each row execute function h2h_audit_private.notify_program_assignment();
create trigger notify_nutrition_plan_assignment after insert on public.nutrition_plans for each row execute function h2h_audit_private.notify_program_assignment();
commit;
