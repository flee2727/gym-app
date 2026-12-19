begin;
-- Supabase may grant function execution directly through default privileges.
-- Revoking PUBLIC alone is insufficient. Only trusted server roles may run it.
revoke execute on function public.enqueue_membership_reminders() from public, anon, authenticated;
grant execute on function public.enqueue_membership_reminders() to service_role;

commit;
