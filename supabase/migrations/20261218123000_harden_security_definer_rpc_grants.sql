-- Tighten public RPC exposure without changing application workflows.
-- Trigger functions are invoked by PostgreSQL triggers; API roles do not need EXECUTE.
REVOKE ALL ON FUNCTION public.community_guard_event_capacity() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.community_notify_event() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.community_notify_message() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.community_notify_rsvp() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.community_prepare_attendee() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.community_prepare_message() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.enqueue_appointment_notification() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.enqueue_booking_notification() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.enqueue_freeze_review_notification() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.guard_class_booking_capacity() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.handle_new_auth_user() FROM PUBLIC, anon, authenticated;

-- These helpers are referenced by authenticated-only RLS policies.
REVOKE ALL ON FUNCTION public.current_app_role() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.current_app_role() TO authenticated;
REVOKE ALL ON FUNCTION public.is_owner() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_owner() TO authenticated;

-- Intentionally public endpoints remain unchanged:
-- get_public_membership_catalogue() serves unauthenticated package prices.
-- submit_owner_application(...) accepts a public owner application.
