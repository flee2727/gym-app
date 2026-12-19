begin;
-- The member may correct only their own active-PT meal and water journal.
grant delete on public.meals,public.water_logs to authenticated;
create policy meals_member_delete on public.meals for delete to authenticated using(
  member_id=(select auth.uid()) and (select public.member_has_active_pt())
);
create policy water_member_delete on public.water_logs for delete to authenticated using(
  member_id=(select auth.uid()) and (select public.member_has_active_pt())
);
commit;
