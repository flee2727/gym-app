-- Normalize private relation grants across hosted and local Supabase defaults.
-- Anonymous visitors read only the exercises catalogue and the explicitly granted RPCs.
do $$
declare r record; col record;
begin
  for r in select c.oid, c.relname from pg_class c join pg_namespace n on n.oid=c.relnamespace
    where n.nspname='public' and c.relkind in ('r','p','v','m') and c.relname <> 'exercises'
  loop
    execute format('revoke all privileges on table public.%I from anon',r.relname);
    for col in select attname from pg_attribute where attrelid=r.oid and attnum>0 and not attisdropped
    loop
      execute format('revoke select (%1$I), insert (%1$I), update (%1$I), references (%1$I) on table public.%2$I from anon',col.attname,r.relname);
    end loop;
  end loop;
end $$;
