-- Allow members to end their own active salon visit from the app.
begin;

create or replace function public.member_checkout()
returns uuid
language plpgsql
security definer
set search_path = ''
as $member_checkout$
declare
  actor uuid := (select auth.uid());
  open_id uuid;
begin
  if actor is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;

  if public.current_app_role() is distinct from 'member'::public.app_role then
    raise exception 'Member role required' using errcode = '42501';
  end if;

  select c.id into open_id
  from public.checkins c
  where c.member_id = actor
    and c.checked_out_at is null
  order by c.checked_in_at desc
  limit 1
  for update;

  if open_id is null then
    raise exception 'No open check-in found';
  end if;

  update public.checkins
  set checked_out_at = now(),
      updated_at = now()
  where id = open_id
    and member_id = actor
    and checked_out_at is null;

  if not found then
    raise exception 'No open check-in found';
  end if;

  return open_id;
end;
$member_checkout$;

revoke all on function public.member_checkout() from public, anon;
grant execute on function public.member_checkout() to authenticated;

commit;
