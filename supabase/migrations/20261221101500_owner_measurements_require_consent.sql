begin;

-- Body measurements are more sensitive than general health data: they require
-- an independently verified adult eligibility record and the member's explicit
-- measurement consent. Keep the owner RPC aligned with the table policies.
create or replace function public.owner_list_body_metrics(
  target_member uuid,
  row_limit integer default 100
)
returns table(
  id uuid,
  recorded_at timestamptz,
  weight_kg numeric,
  body_fat_percent numeric,
  waist_cm numeric,
  chest_cm numeric,
  arm_cm numeric,
  thigh_cm numeric,
  note text,
  recorded_by_name text
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  safe_limit integer;
begin
  if auth.uid() is null or not coalesce(public.is_owner(), false) then
    raise exception 'Owner role required' using errcode = '42501';
  end if;

  if target_member is null then
    raise exception 'Target member is required' using errcode = '22023';
  end if;

  safe_limit := greatest(1, least(coalesce(row_limit, 100), 200));

  if not coalesce(public.has_current_health_consent(target_member), false) then
    return;
  end if;
  if not exists (
    select 1 from public.measurement_consent c
    where c.member_id = target_member and c.allowed
  ) then
    return;
  end if;
  if not coalesce(h2h_audit_private.verified_adult_measurements(target_member), false) then
    return;
  end if;

  insert into public.audit_log(actor_id, action, resource_type, resource_id, details)
  values (
    auth.uid(),
    'read_body_metrics',
    'body_metrics',
    target_member,
    jsonb_build_object('limit', safe_limit)
  );

  return query
  select
    bm.id,
    bm.recorded_at,
    bm.weight_kg,
    bm.body_fat_percent,
    bm.waist_cm,
    bm.chest_cm,
    bm.arm_cm,
    bm.thigh_cm,
    bm.note,
    p.full_name as recorded_by_name
  from public.body_metrics bm
  left join public.profiles p on p.id = bm.recorded_by
  where bm.member_id = target_member
  order by bm.recorded_at desc
  limit safe_limit;
end;
$$;

revoke all on function public.owner_list_body_metrics(uuid, integer) from public, anon;
grant execute on function public.owner_list_body_metrics(uuid, integer) to authenticated;

commit;
