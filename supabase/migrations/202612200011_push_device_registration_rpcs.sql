-- Push token registration must survive a device changing accounts. A direct
-- upsert cannot update another user's token row under RLS, leaving the new
-- account permanently unable to register the same device.
begin;

create or replace function public.register_push_device(
  target_token text,
  target_platform text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := (select auth.uid());
begin
  if actor is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if target_token is null or length(target_token) not between 20 and 4096 then
    raise exception 'Invalid push token' using errcode = '22023';
  end if;
  if target_platform is null or target_platform not in ('android', 'ios') then
    raise exception 'Invalid push platform' using errcode = '22023';
  end if;
  if not exists (select 1 from public.profiles p where p.id = actor) then
    raise exception 'Profile required' using errcode = '42501';
  end if;

  delete from public.push_devices
  where token = target_token and user_id <> actor;

  insert into public.push_devices(user_id, token, platform, updated_at)
  values (actor, target_token, target_platform, now())
  on conflict (token) do update
    set user_id = excluded.user_id,
        platform = excluded.platform,
        updated_at = now();
end;
$$;

create or replace function public.unregister_push_device(target_token text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := (select auth.uid());
begin
  if actor is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if target_token is null then
    return;
  end if;

  delete from public.push_devices
  where token = target_token and user_id = actor;
end;
$$;

revoke all on function public.register_push_device(text, text) from public, anon;
revoke all on function public.unregister_push_device(text) from public, anon;
grant execute on function public.register_push_device(text, text) to authenticated;
grant execute on function public.unregister_push_device(text) to authenticated;

-- Push device writes now go through the audited RPC boundary; clients retain
-- only SELECT for their own rows.
revoke insert, update, delete on public.push_devices from authenticated, anon;
grant select on public.push_devices to authenticated;

commit;
