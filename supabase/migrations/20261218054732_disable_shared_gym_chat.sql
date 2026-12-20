-- Disable the shared all-members salon chat while preserving historical messages.
-- Private PT/member messaging and salon events are unaffected.
begin;

drop trigger if exists community_messages_notify on public.community_messages;
drop trigger if exists community_messages_prepare on public.community_messages;

drop policy if exists community_messages_read_authorized on public.community_messages;
drop policy if exists community_messages_insert_self_authorized on public.community_messages;

revoke all on table public.community_messages from public, anon, authenticated;

do $$
begin
  if exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'community_messages'
  ) then
    alter publication supabase_realtime drop table public.community_messages;
  end if;
end;
$$;

commit;
