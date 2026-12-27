begin;

create schema if not exists h2h_private;
create table h2h_private.member_birth_date_declarations (
  member_id uuid primary key references public.profiles(id) on delete cascade,
  birth_date date not null
);
alter table h2h_private.member_birth_date_declarations enable row level security;
revoke all on h2h_private.member_birth_date_declarations from public, anon, authenticated;
comment on table h2h_private.member_birth_date_declarations is
  'Self-reported birth dates. Never used as evidence of verified age.';

create function public.has_member_birth_date()
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles p
    where p.id = auth.uid() and p.role = 'member'
      and (p.birth_date is not null or exists (
        select 1 from h2h_private.member_birth_date_declarations d
        where d.member_id = p.id
      ))
  );
$$;

create function public.save_member_birth_date(p_birth_date date)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if auth.uid() is null or public.current_app_role() is distinct from 'member'::public.app_role then
    raise exception 'Member role required' using errcode = '42501';
  end if;
  if p_birth_date is null or p_birth_date < date '1900-01-01'
      or p_birth_date > (now() at time zone 'Europe/Istanbul')::date then
    raise exception 'Invalid birth date' using errcode = '22023';
  end if;

  insert into h2h_private.member_birth_date_declarations (member_id, birth_date)
  select p.id, p_birth_date from public.profiles p
  where p.id = auth.uid() and p.role = 'member' and p.birth_date is null
  on conflict (member_id) do nothing;
end;
$$;

revoke all on function public.has_member_birth_date() from public, anon;
revoke all on function public.save_member_birth_date(date) from public, anon;
grant execute on function public.has_member_birth_date() to authenticated;
grant execute on function public.save_member_birth_date(date) to authenticated;

notify pgrst, 'reload schema';
commit;
