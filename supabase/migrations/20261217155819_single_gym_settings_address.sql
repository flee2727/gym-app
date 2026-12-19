-- Store the approved single salon's address alongside its existing settings.
begin;
alter table public.gym_settings
  add column if not exists gym_address text;
commit;
