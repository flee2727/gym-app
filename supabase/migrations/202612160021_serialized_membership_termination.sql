-- Stage 21: serialize membership termination with assignments and audit every change.
begin;

create or replace function public.owner_end_membership(target_membership uuid)
returns void
language plpgsql
security definer
set search_path=''
as $$
declare target_member uuid;
begin
  if (select auth.uid()) is null or not public.is_owner() then
    raise exception 'Owner role required' using errcode='42501';
  end if;

  select member_id into target_member
  from public.memberships
  where id=target_membership;

  if target_member is null then
    raise exception 'Membership not found';
  end if;

  perform pg_advisory_xact_lock(hashtextextended('membership:'||target_member::text,0));

  update public.memberships
     set status='ended'::public.membership_status
   where id=target_membership
     and status='active'::public.membership_status;

  if not found then
    raise exception 'Active membership not found';
  end if;

  insert into public.audit_log(actor_id,action,resource_type,resource_id,details)
  values((select auth.uid()),'update','membership',target_membership,
    jsonb_build_object('status','ended','member_id',target_member));
end;
$$;

revoke all on function public.owner_end_membership(uuid) from public;
grant execute on function public.owner_end_membership(uuid) to authenticated;

commit;
