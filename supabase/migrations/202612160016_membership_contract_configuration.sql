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
