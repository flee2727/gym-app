-- Age review is the authorized place where a member's birth date is recorded.
-- Previously the RPC required profiles.birth_date to already match, but no
-- application path could write that column, so age verification was unreachable.
begin;

create or replace function public.owner_record_age_review(
  target_user uuid,
  reviewed_birth_date date,
  guardian_checked boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  existing_birth_date date;
begin
  if auth.uid() is null or not public.is_owner() or target_user = auth.uid() then
    raise exception 'Authorized owner required' using errcode = '42501';
  end if;
  if reviewed_birth_date is null
     or reviewed_birth_date < date '1900-01-01'
     or reviewed_birth_date > current_date
     or guardian_checked is null then
    raise exception 'Invalid review' using errcode = '22023';
  end if;

  select p.birth_date into existing_birth_date
  from public.profiles p
  where p.id = target_user and p.role = 'member'::public.app_role
  for update;
  if not found then
    raise exception 'Member account not found' using errcode = '22023';
  end if;

  if reviewed_birth_date > (current_date - interval '18 years')::date and not guardian_checked then
    raise exception 'Guardian verification required' using errcode = '22023';
  end if;

  update public.profiles
  set birth_date = reviewed_birth_date
  where id = target_user;

  insert into public.age_verification(
    user_id, verified_birth_date, verified_by, verified_at, guardian_verified_at, revoked_at
  ) values (
    target_user,
    reviewed_birth_date,
    auth.uid(),
    now(),
    case when reviewed_birth_date > (current_date - interval '18 years')::date then now() else null end,
    null
  )
  on conflict (user_id) do update
    set verified_birth_date = excluded.verified_birth_date,
        verified_by = excluded.verified_by,
        verified_at = excluded.verified_at,
        guardian_verified_at = excluded.guardian_verified_at,
        revoked_at = null;

  insert into public.audit_log(actor_id, action, resource_type, resource_id, details)
  values (
    auth.uid(),
    'age_review_recorded',
    'age_verification',
    target_user,
    jsonb_build_object(
      'previous_birth_date', existing_birth_date,
      'verified_birth_date', reviewed_birth_date,
      'guardian_checked', guardian_checked
    )
  );
end;
$$;

revoke all on function public.owner_record_age_review(uuid, date, boolean) from public, anon;
grant execute on function public.owner_record_age_review(uuid, date, boolean) to authenticated;

commit;
