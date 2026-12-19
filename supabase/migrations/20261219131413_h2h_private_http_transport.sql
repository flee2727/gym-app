begin;
create schema if not exists h2h_push_private;
revoke all on schema h2h_push_private from public, anon, authenticated;
create extension if not exists http with schema h2h_push_private;
revoke all on schema h2h_push_private from public, anon, authenticated;
do $$ begin
  if has_schema_privilege('anon','h2h_push_private','USAGE') or has_schema_privilege('authenticated','h2h_push_private','USAGE') then
    raise exception 'Private HTTP schema is exposed';
  end if;
  if (select extnamespace from pg_extension where extname='http') <> 'h2h_push_private'::regnamespace then
    raise exception 'HTTP extension not isolated';
  end if;
end $$;
commit;
