-- Stage 10: atomic membership assignment and controlled termination.
begin;
create or replace function public.owner_assign_membership(target_member uuid,target_package uuid,starts_on timestamptz)
returns uuid language plpgsql security definer set search_path=''
as $$
declare package_row public.membership_packages%rowtype; new_id uuid;
begin
 if not public.is_owner() then raise exception 'Owner role required' using errcode='42501'; end if;
 select * into package_row from public.membership_packages where id=target_package and active for share;
 if not found then raise exception 'Active package not found'; end if;
 if not exists(select 1 from public.profiles where id=target_member and role='member'::public.app_role) then raise exception 'Member not found'; end if;
 update public.memberships set status='ended'::public.membership_status
 where member_id=target_member and status='active'::public.membership_status and ends_at>starts_on;
 insert into public.memberships(member_id,package_id,starts_at,ends_at,status)
 values(target_member,target_package,starts_on,starts_on+make_interval(days=>package_row.duration_days),'active'::public.membership_status)
 returning id into new_id;
 insert into public.audit_log(actor_id,action,resource_type,resource_id,details)
 values((select auth.uid()),'create','membership',new_id,jsonb_build_object('member_id',target_member,'package_id',target_package,'starts_at',starts_on));
 return new_id;
end; $$;
create or replace function public.owner_end_membership(target_membership uuid)
returns void language plpgsql security definer set search_path=''
as $$
begin
 if not public.is_owner() then raise exception 'Owner role required' using errcode='42501'; end if;
 update public.memberships set status='ended'::public.membership_status where id=target_membership and status='active'::public.membership_status;
 if not found then raise exception 'Active membership not found'; end if;
 insert into public.audit_log(actor_id,action,resource_type,resource_id,details)
 values((select auth.uid()),'update','membership',target_membership,jsonb_build_object('status','ended'));
end; $$;
revoke all on function public.owner_assign_membership(uuid,uuid,timestamptz) from public;
revoke all on function public.owner_end_membership(uuid) from public;
grant execute on function public.owner_assign_membership(uuid,uuid,timestamptz) to authenticated;
grant execute on function public.owner_end_membership(uuid) to authenticated;
commit;
