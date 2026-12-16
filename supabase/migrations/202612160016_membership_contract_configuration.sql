-- Stage 16: business-specific membership contract text and version.
begin;

alter table public.gym_settings
  add column if not exists membership_contract_text text,
  add column if not exists membership_contract_version text not null default 'draft-v1';

alter table public.gym_settings
  drop constraint if exists gym_settings_contract_text_valid;

alter table public.gym_settings
  add constraint gym_settings_contract_text_valid
  check (
    membership_contract_text is null
    or length(trim(membership_contract_text)) between 200 and 30000
  );

alter table public.gym_settings
  drop constraint if exists gym_settings_contract_version_valid;

alter table public.gym_settings
  add constraint gym_settings_contract_version_valid
  check (length(trim(membership_contract_version)) between 1 and 40);

comment on column public.gym_settings.membership_contract_text is
  'Business-specific membership contract displayed to members before typed acceptance.';
comment on column public.gym_settings.membership_contract_version is
  'Business-managed contract version recorded with member acceptance.';

commit;

-- Replace the onboarding RPC so contract text/version are checked and hashed server-side.
drop function if exists public.complete_member_onboarding(jsonb,boolean,text,text);

create or replace function public.complete_member_onboarding(
  p_health_answers jsonb,
  p_health_consent boolean,
  p_kvkk_version text,
  p_contract_version text,
  p_signed_name text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_member_id uuid := (select auth.uid());
  current_notice_version text;
  current_contract_version text;
  current_contract_text text;
  safe_answers jsonb;
  field_name text;
begin
  if v_member_id is null or public.current_app_role() is distinct from 'member'::public.app_role then
    raise exception 'Member role required' using errcode='42501';
  end if;
  if p_health_consent is null then raise exception 'Health consent choice is required'; end if;
  if length(trim(coalesce(p_signed_name,'')))<3 then raise exception 'A valid member name is required'; end if;
  if jsonb_typeof(coalesce(p_health_answers,'{}'::jsonb))<>'object' then
    raise exception 'Health answers must be an object';
  end if;

  select gs.kvkk_notice_version,gs.membership_contract_version,gs.membership_contract_text
    into current_notice_version,current_contract_version,current_contract_text
  from public.gym_settings gs
  where gs.kvkk_notice is not null
    and length(trim(gs.kvkk_notice))>=100
    and gs.membership_contract_text is not null
    and length(trim(gs.membership_contract_text))>=200
  order by gs.created_at limit 1;

  if current_notice_version is null or p_kvkk_version is distinct from current_notice_version then
    raise exception 'Current business KVKK notice must be acknowledged';
  end if;
  if current_contract_version is null or p_contract_version is distinct from current_contract_version then
    raise exception 'Current membership contract must be accepted';
  end if;

  safe_answers:=jsonb_build_object(
    'sport_history',p_health_answers->'sport_history',
    'health_data_shared',p_health_consent,
    'intake_version',2
  );
  if p_health_consent then
    foreach field_name in array array[
      'heart_condition','blood_pressure','diabetes','asthma','joint_back_issue',
      'regular_medication','other_condition','none','prefer_not_to_say','other_condition_note'
    ] loop
      if p_health_answers ? field_name then
        safe_answers:=safe_answers||jsonb_build_object(field_name,p_health_answers->field_name);
      end if;
    end loop;
  end if;

  insert into public.health_forms(member_id,answers,risk_level,submitted_at)
  values(v_member_id,safe_answers,'unknown',now())
  on conflict(member_id) do update
    set answers=excluded.answers,risk_level='unknown',submitted_at=excluded.submitted_at;

  insert into public.consents(member_id,consent_kind,version,accepted,accepted_at)
  values
    (v_member_id,'kvkk'::public.consent_type,current_notice_version,true,now()),
    (v_member_id,'health_data'::public.consent_type,'v1.1',p_health_consent,
      case when p_health_consent then now() else null end);

  insert into public.contracts(member_id,contract_version,contract_text_hash,signature_data,signed_at)
  values(
    v_member_id,
    current_contract_version,
    encode(extensions.digest(convert_to(current_contract_text,'UTF8'),'sha256'),'hex'),
    trim(p_signed_name),
    now()
  );
end;
$$;

-- Supabase local defaults may grant newly created public-schema functions to anon.
-- Explicitly remove both direct and inherited public access before granting authenticated members.
revoke all on function public.complete_member_onboarding(jsonb,boolean,text,text,text) from anon, public;
grant execute on function public.complete_member_onboarding(jsonb,boolean,text,text,text) to authenticated;
