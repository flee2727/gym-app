-- Additive indexes with bounded lock wait; preserve existing authorization.
set local lock_timeout = '3s';
set local statement_timeout = '45s';
create index if not exists age_verification_verified_by_idx on public.age_verification (verified_by);
create index if not exists ai_rules_member_id_idx on public.ai_rules (member_id);
create index if not exists announcements_created_by_idx on public.announcements (created_by);
create index if not exists body_metrics_recorded_by_idx on public.body_metrics (recorded_by);
create index if not exists community_event_attendees_user_id_idx on public.community_event_attendees (user_id);
create index if not exists community_events_created_by_idx on public.community_events (created_by);
create index if not exists community_messages_sender_id_idx on public.community_messages (sender_id);
create index if not exists complaints_member_id_idx on public.complaints (member_id);
create index if not exists freeze_requests_member_id_idx on public.freeze_requests (member_id);
create index if not exists freeze_requests_reviewed_by_idx on public.freeze_requests (reviewed_by);
create index if not exists group_classes_instructor_id_idx on public.group_classes (instructor_id);
create index if not exists meals_member_id_idx on public.meals (member_id);
create index if not exists member_achievements_achievement_key_idx on public.member_achievements (achievement_key);
create index if not exists memberships_package_id_idx on public.memberships (package_id);
create index if not exists notification_outbox_recipient_id_idx on public.notification_outbox (recipient_id);
create index if not exists nutrition_plan_items_plan_id_idx on public.nutrition_plan_items (plan_id);
create index if not exists nutrition_plans_staff_id_idx on public.nutrition_plans (staff_id);
create index if not exists pt_assignments_member_id_idx on public.pt_assignments (member_id);
create index if not exists pt_member_messages_member_id_idx on public.pt_member_messages (member_id);
-- Historical production-only delivery ledger; a clean install uses the outbox.
-- Do not create a second ledger or weaken RLS merely for an optional index.
do $optional_push_index$
begin
  if to_regclass('public.push_deliveries') is not null
     and exists (
       select 1 from pg_attribute
       where attrelid = to_regclass('public.push_deliveries')
         and attname = 'token' and not attisdropped
     ) then
    execute 'create index if not exists push_deliveries_token_idx on public.push_deliveries (token)';
  end if;
end;
$optional_push_index$;
create index if not exists staff_leave_requests_reviewed_by_idx on public.staff_leave_requests (reviewed_by);
create index if not exists staff_shifts_created_by_idx on public.staff_shifts (created_by);
create index if not exists water_logs_member_id_idx on public.water_logs (member_id);
create index if not exists weekly_service_plans_created_by_idx on public.weekly_service_plans (created_by);
create index if not exists workout_items_day_id_idx on public.workout_items (day_id);
create index if not exists workout_items_exercise_id_idx on public.workout_items (exercise_id);
create index if not exists workout_logs_exercise_id_idx on public.workout_logs (exercise_id);
create index if not exists workout_logs_member_id_idx on public.workout_logs (member_id);
create index if not exists workout_logs_workout_item_id_idx on public.workout_logs (workout_item_id);
create index if not exists workout_programs_pt_id_idx on public.workout_programs (pt_id);

alter policy "deletion_request_self" on public.account_deletion_requests using ((user_id = (select auth.uid())));
alter policy "age_verification_self" on public.age_verification using ((user_id = (select auth.uid())));
alter policy "ai_transfer_read_self" on public.ai_transfer_permissions using ((user_id = (select auth.uid())));
alter policy "health_consent_guard_metrics" on public.body_metrics using (((member_id = (select auth.uid())) OR has_current_health_consent(member_id))) with check (has_current_health_consent(member_id));
alter policy "health_forms_select_member_assigned_staff" on public.health_forms using (((member_id = (select auth.uid())) OR (has_active_assignment(member_id) AND has_current_health_consent(member_id))));
alter policy "health_consent_guard_analysis" on public.meal_analyses using ((EXISTS ( SELECT 1
   FROM meals m
  WHERE ((m.id = meal_analyses.meal_id) AND ((m.member_id = (select auth.uid())) OR has_current_health_consent(m.member_id))))));
alter policy "health_consent_guard_meals" on public.meals using (((member_id = (select auth.uid())) OR has_current_health_consent(member_id))) with check (has_current_health_consent(member_id));
alter policy "health_consent_guard_nutrition" on public.nutrition_plans using (((member_id = (select auth.uid())) OR (has_current_health_consent(member_id) AND (is_owner() OR has_active_assignment(member_id))))) with check ((has_current_health_consent(member_id) AND has_active_assignment(member_id)));
alter policy "health_consent_guard_water" on public.water_logs using (((member_id = (select auth.uid())) OR (has_active_assignment(member_id) AND has_current_health_consent(member_id)))) with check (has_current_health_consent(member_id));
alter policy "active_assignment_guard_workout" on public.workout_logs using (((member_id = (select auth.uid())) OR is_owner() OR has_active_assignment(member_id, ARRAY['pt'::app_role])));