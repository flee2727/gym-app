-- Add owner-authorized PT appointment creation RPC (direct INSERT on pt_appointments is revoked).
begin;

create or replace function public.owner_create_pt_appointment(
  target_member uuid,
  target_pt uuid,
  starts_on timestamptz,
  ends_on timestamptz,
  initial_status text default 'confirmed',
  note text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  new_id uuid;
  safe_status text := coalesce(nullif(trim(initial_status), ''), 'confirmed');
begin
  if (select auth.uid()) is null or not public.is_owner() then
    raise exception 'Owner role required' using errcode = '42501';
  end if;

  if target_member is null or target_pt is null or starts_on is null or ends_on is null then
    raise exception 'Member, PT, start and end times are required' using errcode = '22023';
  end if;

  if ends_on <= starts_on or ends_on - starts_on > interval '8 hours' then
    raise exception 'Invalid appointment time range' using errcode = '22023';
  end if;

  if safe_status not in ('pending', 'confirmed') then
    raise exception 'Initial status must be pending or confirmed' using errcode = '22023';
  end if;

  if length(coalesce(note, '')) > 500 then
    raise exception 'Note too long' using errcode = '22023';
  end if;

  -- Serialize overlapping checks per participant to avoid race conditions.
  perform pg_advisory_xact_lock(hashtextextended('pt_appt_pt:' || target_pt::text, 0));
  perform pg_advisory_xact_lock(hashtextextended('pt_appt_member:' || target_member::text, 0));

  if not exists (
    select 1 from public.profiles p
    where p.id = target_member and p.role = 'member'::public.app_role
  ) then
    raise exception 'Member account not found' using errcode = '22023';
  end if;

  if not exists (
    select 1 from public.profiles p
    where p.id = target_pt and p.role = 'pt'::public.app_role
  ) then
    raise exception 'PT account not found' using errcode = '22023';
  end if;

  if exists (
    select 1 from public.pt_appointments p
    where (p.pt_id = target_pt or p.member_id = target_member)
      and p.status in ('pending', 'confirmed')
      and p.starts_at < ends_on
      and p.ends_at > starts_on
  ) then
    raise exception 'Overlapping appointment exists' using errcode = '23P01';
  end if;

  insert into public.pt_appointments(member_id, pt_id, starts_at, ends_at, status, member_note)
  values (target_member, target_pt, starts_on, ends_on, safe_status, nullif(trim(note), ''))
  returning id into new_id;

  insert into public.audit_log(actor_id, action, resource_type, resource_id, details)
  values (
    (select auth.uid()),
    'create',
    'pt_appointment',
    new_id,
    jsonb_build_object(
      'member_id', target_member,
      'pt_id', target_pt,
      'starts_at', starts_on,
      'ends_at', ends_on,
      'status', safe_status
    )
  );

  return new_id;
end;
$$;

revoke all on function public.owner_create_pt_appointment(uuid, uuid, timestamptz, timestamptz, text, text) from public, anon;
grant execute on function public.owner_create_pt_appointment(uuid, uuid, timestamptz, timestamptz, text, text) to authenticated;

commit;
