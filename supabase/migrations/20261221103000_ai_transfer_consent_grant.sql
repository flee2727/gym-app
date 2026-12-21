begin;

-- v1 is reserved for the legally approved notice. Until that approval, the
-- application records consent against the draft-v1 text.
alter table public.ai_transfer_permissions
  drop constraint if exists ai_transfer_permissions_notice_version_check;
alter table public.ai_transfer_permissions
  add constraint ai_transfer_permissions_notice_version_check
  check (notice_version in ('draft-v1', 'v1'));

create or replace function public.set_ai_transfer_permission(
  p_accepted boolean,
  p_version text
) returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or p_accepted is null or p_version is null or p_version not in ('draft-v1', 'v1') then
    raise exception 'Invalid request' using errcode = '42501';
  end if;

  insert into public.ai_transfer_permissions(user_id, notice_version, accepted)
  values (auth.uid(), p_version, p_accepted)
  on conflict (user_id) do update
  set notice_version = excluded.notice_version,
      accepted = excluded.accepted,
      updated_at = now();

  insert into public.audit_log(actor_id, action, resource_type, resource_id)
  values (
    auth.uid(),
    case when p_accepted then 'accept_ai_transfer' else 'withdraw_ai_transfer' end,
    'ai_transfer_permissions',
    auth.uid()
  );
end;
$$;

revoke all on function public.set_ai_transfer_permission(boolean, text) from public, anon;
grant execute on function public.set_ai_transfer_permission(boolean, text) to authenticated;

commit;
