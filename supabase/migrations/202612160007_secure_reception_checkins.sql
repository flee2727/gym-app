-- Stage 7: enforce membership validity and single open check-in server-side.
begin;

drop policy if exists checkins_owner_reception_insert on public.checkins;
drop policy if exists checkins_owner_reception_update on public.checkins;

revoke insert, update on public.checkins from authenticated;

create unique index if not exists checkins_one_open_per_member_idx
  on public.checkins(member_id) where checked_out_at is null;

create or replace function public.reception_checkin(target_member uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  created_id uuid;
begin
  if not (
    public.is_owner()
    or public.current_app_role() = 'reception'::public.app_role
  ) then
    raise exception 'Reception or owner role required' using errcode = '42501';
  end if;

  if not exists (
    select 1 from public.profiles p
    where p.id = target_member and p.role = 'member'::public.app_role
  ) then
    raise exception 'Member account not found';
  end if;

  if not exists (
    select 1 from public.memberships m
    where m.member_id = target_member
      and m.status = 'active'::public.membership_status
      and m.starts_at <= now()
      and m.ends_at > now()
  ) then
    raise exception 'No valid active membership';
  end if;

  insert into public.checkins(member_id)
  values (target_member)
  returning id into created_id;

  return created_id;
end;
$$;

create or replace function public.reception_checkout(target_checkin uuid)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  checkout_time timestamptz := now();
  affected integer;
begin
  if not (
    public.is_owner()
    or public.current_app_role() = 'reception'::public.app_role
  ) then
    raise exception 'Reception or owner role required' using errcode = '42501';
  end if;

  update public.checkins
     set checked_out_at = checkout_time
   where id = target_checkin and checked_out_at is null;

  get diagnostics affected = row_count;
  if affected <> 1 then
    raise exception 'Open check-in not found';
  end if;

  return checkout_time;
end;
$$;

revoke all on function public.reception_checkin(uuid) from public;
revoke all on function public.reception_checkout(uuid) from public;
grant execute on function public.reception_checkin(uuid) to authenticated;
grant execute on function public.reception_checkout(uuid) to authenticated;

commit;
