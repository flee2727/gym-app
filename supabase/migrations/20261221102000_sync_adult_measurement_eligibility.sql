begin;

-- Keep the measurement gate in sync with the authoritative age review.
-- Eligibility is never granted from client input; only a valid adult review
-- recorded by an authorized owner can create this row.
create or replace function h2h_audit_private.sync_adult_measurement_eligibility()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  target_member uuid;
begin
  if tg_op = 'DELETE' then
    target_member := old.user_id;
    delete from public.adult_measurement_eligibility where member_id = target_member;
    return null;
  end if;

  target_member := new.user_id;

  if new.revoked_at is null
     and new.verified_by is not null
     and new.verified_birth_date <= (current_date - interval '18 years')::date
     and exists (
       select 1 from public.profiles p
       where p.id = new.user_id
         and p.role = 'member'::public.app_role
         and p.birth_date = new.verified_birth_date
     )
  then
    insert into public.adult_measurement_eligibility(member_id, verified_at)
    values (target_member, coalesce(new.verified_at, now()))
    on conflict (member_id) do update set verified_at = excluded.verified_at;
  else
    delete from public.adult_measurement_eligibility where member_id = target_member;
  end if;

  return null;
end;
$$;

revoke all on function h2h_audit_private.sync_adult_measurement_eligibility() from public, anon, authenticated;

drop trigger if exists age_verification_sync_measurement_eligibility on public.age_verification;
create trigger age_verification_sync_measurement_eligibility
after insert or update or delete on public.age_verification
for each row execute function h2h_audit_private.sync_adult_measurement_eligibility();

-- Backfill installations that already contain valid adult reviews.
insert into public.adult_measurement_eligibility(member_id, verified_at)
select a.user_id, coalesce(a.verified_at, now())
from public.age_verification a
join public.profiles p on p.id = a.user_id
  and p.role = 'member'::public.app_role
  and p.birth_date = a.verified_birth_date
where a.revoked_at is null
  and a.verified_by is not null
  and a.verified_birth_date <= (current_date - interval '18 years')::date
on conflict (member_id) do update set verified_at = excluded.verified_at;

delete from public.adult_measurement_eligibility e
where not exists (
  select 1
  from public.age_verification a
  join public.profiles p on p.id = a.user_id
    and p.role = 'member'::public.app_role
    and p.birth_date = a.verified_birth_date
  where a.user_id = e.member_id
    and a.revoked_at is null
    and a.verified_by is not null
    and a.verified_birth_date <= (current_date - interval '18 years')::date
);

commit;
