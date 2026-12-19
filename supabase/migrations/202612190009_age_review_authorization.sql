begin;
alter table public.age_verification add column verified_by uuid references public.profiles(id) on delete set null;
create function public.owner_record_age_review(target_user uuid, reviewed_birth_date date, guardian_checked boolean) returns void language plpgsql security definer set search_path='' as $$
begin
if auth.uid() is null or not public.is_owner() or target_user=auth.uid() then raise exception 'Authorized owner required' using errcode='42501'; end if;
if reviewed_birth_date is null or reviewed_birth_date<date '1900-01-01' or reviewed_birth_date>current_date or guardian_checked is null then raise exception 'Invalid review' using errcode='22023'; end if;
if not exists(select 1 from public.profiles where id=target_user and role='member' and birth_date=reviewed_birth_date) then raise exception 'Member birth date mismatch' using errcode='22023'; end if;
if reviewed_birth_date>(current_date-interval '18 years')::date and not guardian_checked then raise exception 'Guardian verification required' using errcode='22023'; end if;
insert into public.age_verification(user_id,verified_birth_date,verified_by,verified_at,guardian_verified_at,revoked_at) values(target_user,reviewed_birth_date,auth.uid(),now(),case when reviewed_birth_date>(current_date-interval '18 years')::date then now() else null end,null) on conflict(user_id) do update set verified_birth_date=excluded.verified_birth_date,verified_by=excluded.verified_by,verified_at=excluded.verified_at,guardian_verified_at=excluded.guardian_verified_at,revoked_at=null;
insert into public.audit_log(actor_id,action,resource_type,resource_id) values(auth.uid(),'age_review_recorded','age_verification',target_user);
end $$;
revoke all on function public.owner_record_age_review(uuid,date,boolean) from public,anon;
grant execute on function public.owner_record_age_review(uuid,date,boolean) to authenticated;
create function public.my_age_review_status() returns text language sql stable security definer set search_path='' as $$ select coalesce((select case when a.verified_birth_date<=(current_date-interval '18 years')::date then 'adult_review_recorded' when a.guardian_verified_at is not null then 'guardian_review_recorded' else 'pending' end from public.age_verification a join public.profiles p on p.id=a.user_id and p.birth_date=a.verified_birth_date where a.user_id=auth.uid() and a.revoked_at is null and a.verified_by is not null),'pending') $$;
revoke all on function public.my_age_review_status() from public,anon;
grant execute on function public.my_age_review_status() to authenticated;
commit;