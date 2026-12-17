-- Grant only the server-side operations used by deployed Edge Functions.
-- The service-role key remains server-side; these grants do not change client roles.
begin;

grant select on table public.memberships to service_role;

grant select, insert, update on table public.qr_tokens to service_role;
grant select, insert on table public.checkins to service_role;

grant select, insert, update on table public.meal_analyses to service_role;

commit;
