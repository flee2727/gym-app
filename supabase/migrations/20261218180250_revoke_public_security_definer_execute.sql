-- SECURITY DEFINER functions inherit EXECUTE for PUBLIC unless it is revoked.
-- Only the two intentionally unauthenticated endpoints are allowed to remain
-- callable by anon. Authenticated grants already declared by the feature
-- migrations are preserved; this migration only removes PUBLIC/anon access.
do $$
declare
  r record;
begin
  for r in
    select p.oid as function_oid,
           p.proname,
           pg_get_function_identity_arguments(p.oid) as identity_arguments
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.prosecdef
      and p.oid not in (
        'public.get_public_membership_catalogue()'::regprocedure,
        'public.submit_owner_application(text,text,text,text,text,text)'::regprocedure
      )
  loop
    execute format(
      'revoke execute on function public.%I(%s) from public, anon',
      r.proname,
      r.identity_arguments
    );
  end loop;
end;
$$;

