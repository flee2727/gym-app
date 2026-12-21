-- Allow the trusted push dispatcher to read notification metadata.
grant select on table public.notification_outbox to service_role;
