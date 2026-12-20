begin;

create table public.announcement_reads (
  announcement_id uuid not null references public.announcements(id) on delete cascade,
  member_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  read_at timestamptz not null default now(),
  primary key (announcement_id, member_id)
);
create index announcement_reads_member_idx on public.announcement_reads(member_id, announcement_id);
alter table public.announcement_reads enable row level security;
revoke all on public.announcement_reads from public, anon, authenticated;
grant select on public.announcement_reads to authenticated;
grant insert (announcement_id) on public.announcement_reads to authenticated;
create policy announcement_reads_own_or_owner on public.announcement_reads
for select to authenticated using (member_id = (select auth.uid()) or public.is_owner());
create policy announcement_reads_own_insert on public.announcement_reads
for insert to authenticated with check (
  member_id = (select auth.uid())
  and public.current_app_role() = 'member'::public.app_role
  and exists (select 1 from public.announcements a where a.id = announcement_id and a.published)
);
commit;
