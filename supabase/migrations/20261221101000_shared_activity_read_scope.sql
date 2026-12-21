begin;

-- Keep shared step counts visible only to the people the member was told about:
-- the owner and an actively assigned PT or dietitian.
drop policy if exists activity_read on public.shared_daily_activity;
create policy activity_read on public.shared_daily_activity for select to authenticated using (
  member_id = (select auth.uid())
  or (
    exists (
      select 1 from public.activity_share_preferences p
      where p.member_id = shared_daily_activity.member_id
        and p.share_steps
        and shared_daily_activity.shared_at >= p.updated_at
    )
    and (
      public.is_owner()
      or (
        public.current_app_role() in ('pt'::public.app_role, 'dietitian'::public.app_role)
        and public.has_active_assignment(
          shared_daily_activity.member_id,
          array['pt', 'dietitian']::public.app_role[]
        )
      )
    )
  )
);

commit;
