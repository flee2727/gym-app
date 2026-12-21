-- Limit PT-assignment status to the member and staff authorised for that member.
-- Nutrition RLS policies call this helper for the signed-in member.
create or replace function public.member_has_active_pt(target_member uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select case
    when (select auth.uid()) is null or target_member is null then false
    when (select auth.uid()) <> target_member
      and not coalesce(public.is_owner(), false)
      and not coalesce(public.has_active_assignment(target_member), false)
    then false
    else exists (
      select 1 from public.pt_assignments a
      join public.profiles p on p.id = a.staff_id and p.role = 'pt'::public.app_role
      where a.member_id = target_member and a.staff_role = 'pt'::public.app_role
        and a.active and a.starts_on <= current_date
        and (a.ends_on is null or a.ends_on >= current_date)
    )
  end;
$$;
revoke all on function public.member_has_active_pt(uuid) from public, anon;
grant execute on function public.member_has_active_pt(uuid) to authenticated;
