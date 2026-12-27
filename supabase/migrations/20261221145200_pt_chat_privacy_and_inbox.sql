begin;

-- Keep private numbers out of every public-profile projection and embed.
create schema if not exists h2h_private;
create table h2h_private.pt_phones (
  profile_id uuid primary key references public.profiles(id) on delete cascade,
  phone text not null
);
revoke all on h2h_private.pt_phones from public, anon, authenticated;

insert into h2h_private.pt_phones(profile_id, phone)
select id, phone from public.profiles where role = 'pt' and phone is not null;
update public.profiles set phone = null where role = 'pt' and phone is not null;
alter table public.profiles add constraint pt_phone_is_private
  check (role <> 'pt' or phone is null);

create function h2h_private.store_pt_phone()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if new.role = 'pt'::public.app_role then
    if nullif(btrim(new.phone), '') is not null then
      insert into h2h_private.pt_phones(profile_id, phone)
      values (new.id, btrim(new.phone))
      on conflict (profile_id) do update set phone = excluded.phone;
    elsif tg_argv[0] = 'write' then
      delete from h2h_private.pt_phones where profile_id = new.id;
    end if;
    new.phone := null;
  end if;
  return new;
end;
$$;
revoke all on function h2h_private.store_pt_phone() from public, anon, authenticated;

create trigger a_profile_pt_phone_write before update of phone on public.profiles
for each row execute function h2h_private.store_pt_phone('write');
create trigger b_profile_pt_role_change before update of role on public.profiles
for each row when (old.role is distinct from new.role)
execute function h2h_private.store_pt_phone('role');

create function public.read_private_pt_phones(profile_ids uuid[])
returns table(profile_id uuid, phone text)
language sql stable security definer set search_path = ''
as $$
  select p.profile_id, p.phone from h2h_private.pt_phones p
  where p.profile_id = any(profile_ids)
    and (p.profile_id = (select auth.uid()) or public.is_owner());
$$;
revoke all on function public.read_private_pt_phones(uuid[]) from public, anon;
grant execute on function public.read_private_pt_phones(uuid[]) to authenticated;

create function public.pt_chat_is_available(target_pt uuid, target_member uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select coalesce(
    ((auth.uid() = target_pt and public.current_app_role() = 'pt')
      or (auth.uid() = target_member and public.current_app_role() = 'member'))
    and exists (
      select 1 from public.pt_assignments a
      join public.profiles p on p.id = a.staff_id and p.role = 'pt'
      join public.profiles m on m.id = a.member_id and m.role = 'member'
      where a.staff_id = target_pt and a.member_id = target_member
        and a.staff_role = 'pt' and a.active and a.starts_on <= current_date
        and (a.ends_on is null or a.ends_on >= current_date)
    )
    and public.pt_message_has_active_membership(target_member), false);
$$;
revoke all on function public.pt_chat_is_available(uuid, uuid) from public, anon;
grant execute on function public.pt_chat_is_available(uuid, uuid) to authenticated;

create policy pt_chat_current_assignment on public.pt_member_messages
as restrictive for select to authenticated
using (public.pt_chat_is_available(pt_id, member_id));

create function public.get_pt_chat_inbox()
returns table(pt_id uuid, member_id uuid, peer_name text, last_message text,
  last_message_at timestamptz, unread_count bigint)
language sql stable security invoker set search_path = ''
as $$
  with contacts as (
    select c.peer_name,
      case when public.current_app_role() = 'pt' then auth.uid() else c.peer_id end as pt,
      case when public.current_app_role() = 'pt' then c.peer_id else auth.uid() end as member
    from public.get_pt_message_contacts() c
  )
  select c.pt, c.member, c.peer_name, latest.message, latest.created_at, unread.total
  from contacts c
  left join lateral (
    select m.message, m.created_at from public.pt_member_messages m
    where m.pt_id = c.pt and m.member_id = c.member
    order by m.created_at desc, m.id desc limit 1
  ) latest on true
  cross join lateral (
    select count(*) as total from public.pt_member_messages m
    where m.pt_id = c.pt and m.member_id = c.member
      and m.sender_id <> auth.uid() and m.read_at is null
  ) unread
  where public.pt_chat_is_available(c.pt, c.member)
  order by latest.created_at desc nulls last, c.peer_name, c.pt, c.member;
$$;
revoke all on function public.get_pt_chat_inbox() from public, anon;
grant execute on function public.get_pt_chat_inbox() to authenticated;

create function public.resolve_pt_chat_notification(target_notification uuid)
returns table(pt_id uuid, member_id uuid, peer_name text)
language sql stable security definer set search_path = ''
as $$
  select m.pt_id, m.member_id, p.full_name
  from public.notification_outbox n
  join public.pt_member_messages m on n.dedupe_key = 'pt-message:' || m.id::text
  join public.profiles p on p.id = m.sender_id
  where n.id = target_notification and n.recipient_id = auth.uid()
    and n.event_type = 'pt_message' and n.scheduled_at <= now()
    and m.sender_id <> auth.uid()
    and public.pt_chat_is_available(m.pt_id, m.member_id);
$$;
revoke all on function public.resolve_pt_chat_notification(uuid) from public, anon;
grant execute on function public.resolve_pt_chat_notification(uuid) to authenticated;

alter table public.pt_member_messages add column request_id text;
create unique index pt_chat_sender_request_idx
  on public.pt_member_messages(sender_id, request_id) where request_id is not null;

create function public.send_pt_chat_once(
  target_pt uuid, target_member uuid, message_body text, client_request_id text
)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  result uuid;
begin
  if not public.pt_chat_is_available(target_pt, target_member) then
    raise exception 'Conversation unavailable' using errcode = '42501';
  end if;
  if client_request_id is null or client_request_id !~ '^[0-9a-f]{32}$' then
    raise exception 'Invalid message request ID' using errcode = '22023';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(auth.uid()::text || ':' || client_request_id, 0));
  select m.id into result from public.pt_member_messages m
  where m.sender_id = auth.uid() and m.request_id = client_request_id
    and m.pt_id = target_pt and m.member_id = target_member and m.message = trim(message_body);
  if result is not null then return result; end if;

  result := public.send_pt_member_message(target_pt, target_member, message_body);
  update public.pt_member_messages set request_id = client_request_id where id = result;
  return result;
end;
$$;
revoke all on function public.send_pt_chat_once(uuid, uuid, text, text) from public, anon;
grant execute on function public.send_pt_chat_once(uuid, uuid, text, text) to authenticated;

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
  if not public.pt_chat_is_available(target_pt, target_member) then
    raise exception 'Conversation unavailable' using errcode = '42501';
  end if;
  if actor is null then raise exception 'Authentication required' using errcode='28000'; end if;
  if message_body is null or length(trim(message_body)) < 1 or length(message_body) > 2000 then
    raise exception 'Message must contain 1 to 2000 characters';
  end if;
  actor_role := public.current_app_role();

  if actor_role = 'member'::public.app_role then
    if target_member is distinct from actor
      or not public.pt_message_has_active_membership(actor)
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
      or not public.pt_message_has_active_membership(target_member) then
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
revoke all on function public.send_pt_member_message(uuid, uuid, text) from public, anon;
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
as $$
declare
  actor uuid := (select auth.uid());
  actor_role public.app_role;
  affected integer;
begin
  if not public.pt_chat_is_available(target_pt, target_member) then
    raise exception 'Conversation unavailable' using errcode = '42501';
  end if;
  if actor is null then
    raise exception 'Authentication required' using errcode='28000';
  end if;
  actor_role := public.current_app_role();

  if actor_role = 'member'::public.app_role then
    if target_member is distinct from actor
      or not public.pt_message_has_active_membership(actor)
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
      or not public.pt_message_has_active_membership(target_member) then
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
$$;

commit;
