-- Stage 12: public gym contact phone.
begin;

alter table public.gym_settings
  add column if not exists contact_phone text;

alter table public.gym_settings
  drop constraint if exists gym_settings_contact_phone_valid;

alter table public.gym_settings
  add constraint gym_settings_contact_phone_valid
  check (
    contact_phone is null
    or (
      length(trim(contact_phone)) between 7 and 24
      and contact_phone ~ '^[+0-9() .-]+$'
    )
  );

comment on column public.gym_settings.contact_phone is
  'Gym public contact phone number; readable by authenticated members, editable only by owner via existing RLS.';

commit;
