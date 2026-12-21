begin;

-- The push dispatcher runs with the service role and needs to mark processed
-- notifications and remove dead FCM tokens. Keep the grants explicit so the
-- worker does not depend on default project privileges.
grant select, update on table public.notification_outbox to service_role;
grant select, delete on table public.push_devices to service_role;

commit;
