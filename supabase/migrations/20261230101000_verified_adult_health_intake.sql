begin;

create function h2h_private.is_verified_adult_for_health(target_member uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1
    from public.age_verification a
    join public.profiles p on p.id = a.user_id and p.birth_date = a.verified_birth_date
    where a.user_id = target_member and a.revoked_at is null
      and a.verified_by is not null
      and a.verified_birth_date <= ((now() at time zone 'Europe/Istanbul')::date - interval '18 years')::date
  );
$$;
revoke all on function h2h_private.is_verified_adult_for_health(uuid) from public, anon, authenticated;

-- Preserve the deployed onboarding routine's document, validation and atomic
-- save logic behind a single guarded, authenticated entry point.
alter function public.complete_member_onboarding(jsonb,boolean,text,text,text)
  set schema h2h_private;
revoke all on function h2h_private.complete_member_onboarding(jsonb,boolean,text,text,text)
  from public, anon, authenticated;

create function public.complete_member_onboarding(
  p_health_answers jsonb, p_health_consent boolean, p_kvkk_version text,
  p_contract_version text, p_signed_name text
) returns void language plpgsql security definer set search_path = ''
as $$
declare
  member_id uuid := auth.uid();
begin
  if member_id is null or public.current_app_role() is distinct from 'member'::public.app_role then
    raise exception 'Member role required' using errcode = '42501';
  end if;
  perform 1 from public.profiles where id = member_id for update;

  if p_health_consent and not h2h_private.is_verified_adult_for_health(member_id) then
    -- Older apps can still finish registration. The response and consent
    -- choice are discarded together, including information in free text.
    p_health_consent := false;
    p_health_answers := jsonb_build_object('sport_history', p_health_answers -> 'sport_history');
  end if;
  if not p_health_consent then
    -- sport_history is a categorical form value, never an arbitrary string.
    p_health_answers := case when (p_health_answers ->> 'sport_history') in
      ('never','under_1_month','1_3_months','3_6_months','6_12_months','over_1_year')
      then jsonb_build_object('sport_history', p_health_answers -> 'sport_history')
      else '{}'::jsonb end;
  end if;
  perform h2h_private.complete_member_onboarding(
    p_health_answers, p_health_consent, p_kvkk_version, p_contract_version, p_signed_name
  );
end;
$$;
revoke all on function public.complete_member_onboarding(jsonb,boolean,text,text,text) from public, anon;
grant execute on function public.complete_member_onboarding(jsonb,boolean,text,text,text) to authenticated;

-- Existing data cannot be read by staff through consent-based paths if the
-- account is unverified, including when an earlier app stored a consent row.
create or replace function public.has_current_health_consent(target_member uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select case when auth.uid() is not null
    and (auth.uid() = target_member or public.is_owner() or public.has_active_assignment(target_member))
    and h2h_private.is_verified_adult_for_health(target_member)
    then coalesce((
      select c.accepted from public.consents c
      where c.member_id = target_member and c.consent_kind = 'health_data' and c.version = 'v1.1'
      order by c.created_at desc, c.accepted asc, c.id desc limit 1
    ), false)
    else false end;
$$;

notify pgrst, 'reload schema';
commit;
