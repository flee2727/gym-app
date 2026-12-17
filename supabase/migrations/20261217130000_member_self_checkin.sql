-- Member self check-in from the authenticated app; reception remains responsible for checkout.
begin;

create or replace function public.member_checkin()
returns uuid
language plpgsql
security definer
set search_path = '';
as $member_checkin$;
declare
  actor uuid := (select auth.uid());
  open_id uuid;
  new_id uuid;
begin
  if actor is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if public.current_app_role() is distinct from 'member'::public.app_role then
    raise exception 'Member role required' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.memberships m
    where m.member_id = actor
      and m.status = 'active'::public.membership_status
      and m.starts_at <= now()
      and m.ends_at > now()
  ) then
    raise exception 'No valid active membership' using errcode = '42501';
  end if;

  select c.id into open_id
  from public.checkins c
  where c.member_id = actor and c.checked_out_at is null
  order by c.checked_in_at desc
  limit 1
  for update;

  if open_id is not null then
    return open_id;
  end if;

  insert into public.checkins(member_id)
  values (actor)
  returning id into new_id;

  return new_id;
exception
  when unique_violation then
    select c.id into open_id
    from public.checkins c
    where c.member_id = actor and c.checked_out_at is null
    order by c.checked_in_at desc
    limit 1;
    if open_id is not null then
      return open_id;
    end if;
    raise;
end;
$member_checkin$;

revoke all on function public.member_checkin() from public, anon;
grant execute on function public.member_checkin() to authenticated;

commit;
