begin;

-- Platform administration is an out-of-band app_metadata claim, never a client-editable profile role.
create or replace function public.platform_admin_list_owner_applications()
returns table (
  id uuid, applicant_name text, email text, gym_name text, gym_address text,
  gym_phone text, business_registration_number text, status text,
  review_note text, created_at timestamptz
)
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null
     or coalesce(auth.jwt() -> 'app_metadata' ->> 'platform_admin', 'false') <> 'true' then
    raise exception 'Platform administrator access required' using errcode = '42501';
  end if;

  return query
    select a.id, a.applicant_name, a.email, a.gym_name, a.gym_address,
           a.gym_phone, a.business_registration_number, a.status,
           a.review_note, a.created_at
    from public.owner_applications a
    order by (a.status = 'pending') desc, a.created_at desc;
end;
$$;

create or replace function public.platform_admin_review_owner_application(
  application_id uuid,
  decision text,
  decision_note text default null
) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  application_row public.owner_applications%rowtype;
  target_user_id uuid;
  clean_note text := nullif(trim(coalesce(decision_note, '')), '');
begin
  if auth.uid() is null
     or coalesce(auth.jwt() -> 'app_metadata' ->> 'platform_admin', 'false') <> 'true' then
    raise exception 'Platform administrator access required' using errcode = '42501';
  end if;

  if decision not in ('approved', 'rejected') then
    raise exception 'Invalid review decision' using errcode = '22023';
  end if;
  if decision = 'rejected' and clean_note is null then
    raise exception 'Rejection reason is required' using errcode = '22023';
  end if;

  -- Serialize all owner reviews and lock the selected pending application.
  perform pg_advisory_xact_lock(hashtextextended('h2hfitness-single-owner-review', 0));
  select * into application_row
  from public.owner_applications
  where id = application_id and status = 'pending'
  for update;

  if not found then
    raise exception 'Pending application not found or already reviewed' using errcode = 'P0002';
  end if;

  if decision = 'approved' then
    if exists (select 1 from public.profiles p where p.role = 'owner'::public.app_role)
       or exists (select 1 from public.owner_applications a where a.status = 'approved') then
      raise exception 'A salon owner is already configured' using errcode = '23505';
    end if;

    select u.id into target_user_id
    from auth.users u
    where lower(u.email) = application_row.email
      and u.email_confirmed_at is not null;

    if target_user_id is null then
      raise exception 'Applicant must register and verify the same email first' using errcode = '22023';
    end if;

    update public.profiles
    set role = 'owner'::public.app_role,
        full_name = application_row.applicant_name,
        updated_at = now()
    where id = target_user_id
      and role = 'member'::public.app_role;

    if not found then
      raise exception 'Verified applicant member profile not found or not eligible' using errcode = '22023';
    end if;

    update public.gym_settings
    set gym_name = application_row.gym_name,
        gym_address = application_row.gym_address,
        contact_phone = application_row.gym_phone,
        updated_at = now()
    where id = (select gs.id from public.gym_settings gs order by gs.created_at limit 1);

    if not found then
      insert into public.gym_settings (gym_name, gym_address, contact_phone)
      values (application_row.gym_name, application_row.gym_address, application_row.gym_phone);
    end if;
  end if;

  update public.owner_applications
  set status = decision,
      review_note = case when decision = 'rejected' then clean_note else coalesce(clean_note, 'Platform administrator approved') end,
      reviewed_at = now()
  where id = application_row.id;
end;
$$;

revoke all on function public.platform_admin_list_owner_applications() from public, anon;
revoke all on function public.platform_admin_review_owner_application(uuid, text, text) from public, anon;
grant execute on function public.platform_admin_list_owner_applications() to authenticated;
grant execute on function public.platform_admin_review_owner_application(uuid, text, text) to authenticated;

commit;
