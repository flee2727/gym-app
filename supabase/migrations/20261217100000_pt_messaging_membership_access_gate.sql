-- Stage 24: PT-only member messaging and server-enforced expired-membership access gate.
begin;

create or replace function public.has_current_membership(target_member uuid)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  actor uuid := (select auth.uid());
  actor_role public.app_role;
begin
  if actor is null or target_member is null then
    return false;
  end if;
  actor_role := public.current_app_role();

  -- A member can check only their own subscription. A PT can check only
  -- members currently assigned to them. This prevents membership-status
  -- probing for unrelated accounts through this helper.
  if target_member is distinct from actor
    and not (
      actor_role = 'pt'::public.app_role
      and public.has_active_assignment(
        target_member, array['pt']::public.app_role[]
      )
    ) then
    return false;
  end if;

  return exists (
    select 1
    from public.memberships m
    where m.member_id = target_member
      and m.status = 'active'::public.membership_status
      and m.starts_at <= now()
      and m.ends_at > now()
  );
end;
$$;
revoke all on function public.has_current_membership(uuid) from public;
grant execute on function public.has_current_membership(uuid) to authenticated;

-- Restrictive policies add a subscription gate without weakening existing
-- owner/staff policies. Staff access to their assigned members is unaffected.
do $$
declare item record;
begin
  for item in
    select distinct c.relname as table_name
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    join information_schema.columns col
      on col.table_schema = n.nspname
     and col.table_name = c.relname
     and col.column_name = 'member_id'
    where n.nspname = 'public'
      and c.relkind = 'r'
      and c.relrowsecurity
      and c.relname not in ('memberships', 'profiles', 'membership_packages', 'gym_settings')
  loop
    if not exists (
      select 1 from pg_policy p
      where p.polrelid = format('public.%I', item.table_name)::regclass
        and p.polname = 'active_membership_required'
    ) then
      execute format(
        'create policy active_membership_required on public.%I as restrictive for all to authenticated using (public.current_app_role() is distinct from ''member''::public.app_role or public.has_current_membership((select auth.uid()))) with check (public.current_app_role() is distinct from ''member''::public.app_role or public.has_current_membership((select auth.uid())))',
        item.table_name
      );
    end if;
  end loop;
end;
$$;

-- The notification inbox is also hidden from expired member accounts.
drop policy if exists notification_inbox_membership_required on public.notification_outbox;
create policy notification_inbox_membership_required
on public.notification_outbox as restrictive
for select to authenticated
using (
  public.current_app_role() is distinct from 'member'::public.app_role
  or public.has_current_membership((select auth.uid()))
);

create table if not exists public.pt_member_messages (
  id uuid primary key default gen_random_uuid(),
  pt_id uuid not null references public.profiles(id) on delete cascade,
  member_id uuid not null references public.profiles(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  message text not null check (length(trim(message)) between 1 and 2000),
  created_at timestamptz not null default now(),
  read_at timestamptz,
  constraint pt_member_messages_sender_is_participant
    check (sender_id = pt_id or sender_id = member_id)
);
create index if not exists pt_member_messages_thread_idx
  on public.pt_member_messages(pt_id, member_id, created_at desc);

alter table public.pt_member_messages enable row level security;
grant select on public.pt_member_messages to authenticated;
revoke insert, update, delete on public.pt_member_messages from authenticated;

create or replace function public.get_pt_message_contacts()
returns table(peer_id uuid, peer_name text)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare actor uuid := (select auth.uid()); actor_role public.app_role;
begin
  if actor is null then raise exception 'Authentication required' using errcode='28000'; end if;
  actor_role := public.current_app_role();
  if actor_role = 'member'::public.app_role then
    if not public.has_current_membership(actor) then
      raise exception 'Active membership required' using errcode='42501';
    end if;
    return query
      select p.id, p.full_name
      from public.pt_assignments a
      join public.profiles p on p.id = a.staff_id
      where a.member_id = actor and a.staff_role = 'pt'::public.app_role and a.active
      order by p.full_name;
  elsif actor_role = 'pt'::public.app_role then
    return query
      select p.id, p.full_name
      from public.pt_assignments a
      join public.profiles p on p.id = a.member_id
      where a.staff_id = actor and a.staff_role = 'pt'::public.app_role and a.active
        and public.has_current_membership(a.member_id)
      order by p.full_name;
  else
    raise exception 'PT and assigned member access only' using errcode='42501';
  end if;
end;
$$;
revoke all on function public.get_pt_message_contacts() from public;
grant execute on function public.get_pt_message_contacts() to authenticated;

create policy pt_member_messages_participant_read
on public.pt_member_messages
for select to authenticated
using (
  (
    sender_id is not null
    and member_id = (select auth.uid())
    and public.current_app_role() = 'member'::public.app_role
    and public.has_current_membership(member_id)
    and exists (
      select 1 from public.pt_assignments a
      where a.member_id = pt_member_messages.member_id
        and a.staff_id = pt_member_messages.pt_id
        and a.staff_role = 'pt'::public.app_role
        and a.active
    )
  )
  or (
    pt_id = (select auth.uid())
    and public.current_app_role() = 'pt'::public.app_role
    and public.has_active_assignment(member_id, array['pt']::public.app_role[])
    and public.has_current_membership(member_id)
  )
);

create or replace function public.send_pt_member_message(
  target_pt uuid,
  target_member uuid,
  message_body text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := (select auth.uid());
  actor_role public.app_role;
  new_message_id uuid;
  recipient uuid;
begin
  if actor is null then raise exception 'Authentication required' using errcode='28000'; end if;
  if message_body is null or length(trim(message_body)) < 1 or length(message_body) > 2000 then
    raise exception 'Message must contain 1 to 2000 characters';
  end if;
  actor_role := public.current_app_role();

  if actor_role = 'member'::public.app_role then
    if target_member is distinct from actor
      or not public.has_current_membership(actor)
      or not exists (
        select 1 from public.pt_assignments a
        where a.member_id = actor and a.staff_id = target_pt
          and a.staff_role = 'pt'::public.app_role and a.active
      ) then
      raise exception 'Only an assigned PT can be contacted with an active membership' using errcode='42501';
    end if;
    recipient := target_pt;
  elsif actor_role = 'pt'::public.app_role then
    if target_pt is distinct from actor
      or not public.has_active_assignment(target_member, array['pt']::public.app_role[])
      or not public.has_current_membership(target_member) then
      raise exception 'Only assigned members with an active membership can be contacted' using errcode='42501';
    end if;
    recipient := target_member;
  else
    raise exception 'PT and member messaging only' using errcode='42501';
  end if;

  insert into public.pt_member_messages(pt_id, member_id, sender_id, message)
  values(target_pt, target_member, actor, trim(message_body))
  returning id into new_message_id;

  insert into public.notification_outbox(recipient_id, event_type, title, body, dedupe_key)
  values (
    recipient,
    'pt_message',
    'Yeni PT mesajı',
    'PT/üye sohbetinde yeni bir mesajın var.',
    'pt-message:' || new_message_id::text
  )
  on conflict(dedupe_key) do nothing;

  return new_message_id;
end;
$$;
revoke all on function public.send_pt_member_message(uuid, uuid, text) from public;
grant execute on function public.send_pt_member_message(uuid, uuid, text) to authenticated;


-- Read receipts are written only by a conversation participant. The function
-- repeats the same active assignment and membership checks used for sending.
create or replace function public.mark_pt_member_messages_read(
  target_pt uuid,
  target_member uuid
)
returns integer
language plpgsql
security definer
set search_path = ''
as $
declare
  actor uuid := (select auth.uid());
  actor_role public.app_role;
  affected integer;
begin
  if actor is null then
    raise exception 'Authentication required' using errcode='28000';
  end if;
  actor_role := public.current_app_role();

  if actor_role = 'member'::public.app_role then
    if target_member is distinct from actor
      or not public.has_current_membership(actor)
      or not exists (
        select 1 from public.pt_assignments a
        where a.member_id = actor
          and a.staff_id = target_pt
          and a.staff_role = 'pt'::public.app_role
          and a.active
      ) then
      raise exception 'Conversation access denied' using errcode='42501';
    end if;
  elsif actor_role = 'pt'::public.app_role then
    if target_pt is distinct from actor
      or not public.has_active_assignment(
        target_member, array['pt']::public.app_role[]
      )
      or not public.has_current_membership(target_member) then
      raise exception 'Conversation access denied' using errcode='42501';
    end if;
  else
    raise exception 'PT and member messaging only' using errcode='42501';
  end if;

  update public.pt_member_messages
  set read_at = now()
  where pt_id = target_pt
    and member_id = target_member
    and sender_id <> actor
    and read_at is null;

  get diagnostics affected = row_count;
  return affected;
end;
$;
revoke all on function public.mark_pt_member_messages_read(uuid, uuid) from public;
grant execute on function public.mark_pt_member_messages_read(uuid, uuid) to authenticated;

-- Enable live chat updates without creating or modifying objects in the
-- protected realtime schema.

do $
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'pt_member_messages'
  ) then
    alter publication supabase_realtime add table public.pt_member_messages;
  end if;
end;
$;

commit;
