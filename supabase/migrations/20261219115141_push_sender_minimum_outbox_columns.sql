begin; grant select(id,recipient_id,scheduled_at,created_at,read_at) on public.notification_outbox to service_role; commit;
