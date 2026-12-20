-- Public read-only catalogue for people who have not signed in.
-- The RPC exposes only published package fields and the gym's public name/phone.
begin;

create or replace function public.get_public_membership_catalogue()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'gym_name', (
      select gs.gym_name
      from public.gym_settings gs
      order by gs.created_at
      limit 1
    ),
    'contact_phone', (
      select gs.contact_phone
      from public.gym_settings gs
      order by gs.created_at
      limit 1
    ),
    'packages', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'id', p.id,
          'name', p.name,
          'duration_days', p.duration_days,
          'price', p.price
        )
        order by p.price, p.duration_days
      )
      from public.membership_packages p
      where p.active = true
    ), '[]'::jsonb)
  );
$$;

revoke all on function public.get_public_membership_catalogue() from public;
revoke all on table public.membership_packages, public.gym_settings from anon;
grant execute on function public.get_public_membership_catalogue() to anon, authenticated;

commit;
