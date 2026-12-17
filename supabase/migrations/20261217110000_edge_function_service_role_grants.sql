-- Grant only the server-side operations used by deployed Edge Functions.
-- The service-role key remains server-side; these grants do not change client roles.
begin;

-- QR tokens are server-only credentials and must never be readable by app clients.
alter table public.qr_tokens enable row level security;
revoke all privileges on table public.qr_tokens from public, anon, authenticated;

grant select on table public.memberships to service_role;

grant select, insert, update on table public.qr_tokens to service_role;
grant select, insert on table public.checkins to service_role;

grant select, insert, update on table public.meal_analyses to service_role;

commit;
