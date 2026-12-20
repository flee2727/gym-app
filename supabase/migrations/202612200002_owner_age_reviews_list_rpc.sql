-- Owner-only read RPC listing age/guardian review statuses for member accounts.
begin;

create or replace function public.owner_list_age_reviews()
returns table (
  user_id uuid,
  full_name text,
  verified_birth_date date,
  verified_at timestamptz,
  guardian_verified_at timestamptz,
  revoked_at timestamptz,
  review_status text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null or not public.is_owner() then
    raise exception 'Owner role required' using errcode = '42501';
  end if;

  return query
  select
    p.id as user_id,
    p.full_name,
    a.verified_birth_date,
    a.verified_at,
    a.guardian_verified_at,
    a.revoked_at,
    case
      when a.revoked_at is not null then 'revoked'
      when a.verified_by is not null and p.birth_date = a.verified_birth_date and a.verified_birth_date <= (current_date - interval '18 years')::date then 'adult_review_recorded'
      when a.verified_by is not null and p.birth_date = a.verified_birth_date and a.guardian_verified_at is not null then 'guardian_review_recorded'
      else 'pending'
    end as review_status
  from public.profiles p
  left join public.age_verification a on a.user_id = p.id
  where p.role = 'member'::public.app_role
  order by
    case when a.user_id is null or a.revoked_at is not null then 0 else 1 end,
    p.full_name nulls last,
    p.id;
end;
$$;

revoke all on function public.owner_list_age_reviews() from public, anon;
grant execute on function public.owner_list_age_reviews() to authenticated;

commit;
