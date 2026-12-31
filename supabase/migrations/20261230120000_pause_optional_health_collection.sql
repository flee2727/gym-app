begin;

-- A named server switch keeps the temporary pause visible to clients and RLS.
-- Reopening requires a reviewed migration after the transfer basis is verified.
create function public.optional_health_collection_paused()
returns boolean language sql stable set search_path = ''
as $$ select true; $$;
revoke all on function public.optional_health_collection_paused() from public, anon;
grant execute on function public.optional_health_collection_paused() to authenticated;

CREATE OR REPLACE FUNCTION h2h_private.complete_member_onboarding(p_health_answers jsonb, p_health_consent boolean, p_kvkk_version text, p_contract_version text, p_signed_name text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
  perform 1 from public.profiles where id=v_member_id for update;
  if octet_length(coalesce(p_health_answers::text,''))>16384 or length(coalesce(p_signed_name,''))>200 then raise exception 'Input too large' using errcode='22023'; end if;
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

  if public.optional_health_collection_paused() then
    -- Keep the required intake marker for new memberships. A legal-document
    -- renewal must not replace an existing health declaration or consent.
    insert into public.health_forms(member_id,answers,risk_level,submitted_at)
    values (v_member_id, jsonb_build_object('health_data_shared', false, 'intake_version', 2), 'unknown', now())
    on conflict (member_id) do nothing;

    insert into public.consents(member_id,consent_kind,version,accepted,accepted_at)
    values (v_member_id,'kvkk'::public.consent_type,current_notice_version,true,now());
  else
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

  end if;

  insert into public.contracts(member_id,contract_version,contract_text_hash,signature_data,signed_at)
  values(
    v_member_id,
    current_contract_version,
    encode(extensions.digest(convert_to(current_contract_text,'UTF8'),'sha256'),'hex'),
    trim(p_signed_name),
    now()
  );
end;
$function$;

-- Keep the existing member-only access rules after the pause. During the
-- pause the member can still view their existing data and withdraw sharing.
create policy shared_activity_pause_insert on public.shared_daily_activity
as restrictive for insert to authenticated
with check (not (select public.optional_health_collection_paused()));

create policy shared_activity_pause_update on public.shared_daily_activity
as restrictive for update to authenticated
using (not (select public.optional_health_collection_paused()))
with check (not (select public.optional_health_collection_paused()));

create policy shared_activity_pause_staff_read on public.shared_daily_activity
as restrictive for select to authenticated
using (member_id = (select auth.uid()) or not (select public.optional_health_collection_paused()));

create policy activity_opt_in_pause_insert on public.activity_share_preferences
as restrictive for insert to authenticated
with check (not share_steps or not (select public.optional_health_collection_paused()));

create policy activity_opt_in_pause_update on public.activity_share_preferences
as restrictive for update to authenticated
using (true)
with check (not share_steps or not (select public.optional_health_collection_paused()));

notify pgrst, 'reload schema';
commit;
