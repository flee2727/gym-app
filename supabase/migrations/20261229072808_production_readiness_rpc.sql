create or replace function public.h2h_readiness() returns boolean language sql stable security invoker set search_path = '' as $$ select true $$;
revoke all on function public.h2h_readiness() from public;
grant execute on function public.h2h_readiness() to anon, authenticated, service_role;
