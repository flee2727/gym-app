-- TRUNCATE is not a row-level operation and therefore not protected by RLS.
-- Supabase default grants on newer relations can include this privilege.
-- Keep existing SELECT/INSERT/UPDATE/DELETE grants and policies unchanged.
do $$
declare r record;
begin
  for r in
    select c.oid, c.relname
    from pg_class c join pg_namespace n on n.oid=c.relnamespace
    where n.nspname='public' and c.relkind in ('r','p')
  loop
    execute format('revoke truncate on table public.%I from public, anon, authenticated',r.relname);
    if has_table_privilege('anon',r.oid,'TRUNCATE')
       or has_table_privilege('authenticated',r.oid,'TRUNCATE') then
      raise exception 'Unexpected inherited client truncate privilege for %',r.relname;
    end if;
  end loop;
end $$;
alter default privileges in schema public revoke truncate on tables from public, anon, authenticated;
