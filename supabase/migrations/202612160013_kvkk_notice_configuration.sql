-- Stage 13: business-specific KVKK information notice.
begin;

alter table public.gym_settings
  add column if not exists kvkk_notice text,
  add column if not exists kvkk_notice_version text not null default 'v1';

alter table public.gym_settings
  drop constraint if exists gym_settings_kvkk_notice_valid;

alter table public.gym_settings
  add constraint gym_settings_kvkk_notice_valid
  check (
    kvkk_notice is null
    or length(trim(kvkk_notice)) between 100 and 20000
  );

alter table public.gym_settings
  drop constraint if exists gym_settings_kvkk_notice_version_valid;

alter table public.gym_settings
  add constraint gym_settings_kvkk_notice_version_valid
  check (length(trim(kvkk_notice_version)) between 1 and 32);

comment on column public.gym_settings.kvkk_notice is
  'Business-specific KVKK information notice shown to members before acknowledgement.';
comment on column public.gym_settings.kvkk_notice_version is
  'Owner-managed notice version stored with each member acknowledgement.';

commit;
