# Single-gym owner application review

This release intentionally supports one H2HFITNESS gym only. It does not introduce tenant IDs or multi-gym routing.

## Review workflow

1. Applicants use **Salon sahibi başvurusu yap** on the sign-in screen.
2. The form writes a pending row through `public.submit_owner_application`. It does not create an Auth account and cannot assign any role.
3. The platform operator reviews `public.owner_applications` in the Supabase Dashboard. Verify the business and applicant independently before approval.
4. Ask the applicant to create a normal account with the exact email used in the application and verify that email.
5. Only after verification, run the approval transaction below in the Supabase SQL Editor, replacing the UUID with the application ID.

## Approve one application

```sql
begin;

do $$
declare
  application_row public.owner_applications%rowtype;
  target_user_id uuid;
begin
  select * into application_row
  from public.owner_applications
  where id = 'REPLACE-WITH-APPLICATION-UUID'::uuid
    and status = 'pending'
  for update;

  if not found then
    raise exception 'Pending application not found';
  end if;

  if exists (select 1 from public.profiles where role = 'owner'::public.app_role) then
    raise exception 'An owner is already configured for this single-gym installation';
  end if;

  select u.id into target_user_id
  from auth.users u
  where lower(u.email) = application_row.email
    and u.email_confirmed_at is not null;

  if target_user_id is null then
    raise exception 'Applicant must first create an account and verify the application email';
  end if;

  update public.profiles
  set role = 'owner'::public.app_role,
      full_name = application_row.applicant_name,
      updated_at = now()
  where id = target_user_id
    and role = 'member'::public.app_role;

  if not found then
    raise exception 'A member profile was not found or is not eligible for owner promotion';
  end if;

  update public.gym_settings
  set gym_name = application_row.gym_name,
      gym_address = application_row.gym_address,
      contact_phone = application_row.gym_phone,
      updated_at = now()
  where id = (
    select id from public.gym_settings order by created_at limit 1
  );

  if not found then
    insert into public.gym_settings (gym_name, gym_address, contact_phone)
    values (application_row.gym_name, application_row.gym_address, application_row.gym_phone);
  end if;

  update public.owner_applications
  set status = 'approved', reviewed_at = now(), review_note = 'Approved by platform operator'
  where id = application_row.id;
end;
$$;

commit;
```

The unique approved-application index and owner check prevent a second salon owner from being approved.

## Reject an application

```sql
update public.owner_applications
set status = 'rejected',
    reviewed_at = now(),
    review_note = 'REPLACE-WITH-REVIEW-REASON'
where id = 'REPLACE-WITH-APPLICATION-UUID'::uuid
  and status = 'pending';
```

Do not expose the Supabase service-role key in the app. Do not grant applicants direct UPDATE access to applications or profiles.
