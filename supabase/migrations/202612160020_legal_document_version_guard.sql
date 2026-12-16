-- Stage 20: enforce legal document version bumps in the database.
begin;

create or replace function public.guard_legal_document_versions()
returns trigger
language plpgsql
set search_path=''
as $$
begin
  if old.kvkk_notice is not null
     and new.kvkk_notice is distinct from old.kvkk_notice
     and new.kvkk_notice_version is not distinct from old.kvkk_notice_version then
    raise exception 'KVKK notice changed; increment kvkk_notice_version';
  end if;
  if old.membership_contract_text is not null
     and new.membership_contract_text is distinct from old.membership_contract_text
     and new.membership_contract_version is not distinct from old.membership_contract_version then
    raise exception 'Membership contract changed; increment membership_contract_version';
  end if;
  return new;
end;
$$;

drop trigger if exists gym_settings_legal_version_guard on public.gym_settings;
create trigger gym_settings_legal_version_guard
before update on public.gym_settings
for each row execute function public.guard_legal_document_versions();

revoke all on function public.guard_legal_document_versions() from public;

commit;
