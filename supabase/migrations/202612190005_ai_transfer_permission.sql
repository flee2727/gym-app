begin;
create table public.ai_transfer_permissions (user_id uuid primary key references public.profiles(id) on delete cascade, notice_version text not null check(notice_version='draft-v1'), accepted boolean not null default false, updated_at timestamptz not null default now());
alter table public.ai_transfer_permissions enable row level security;
revoke all on public.ai_transfer_permissions from public,anon,authenticated;
grant select on public.ai_transfer_permissions to authenticated;
create policy ai_transfer_read_self on public.ai_transfer_permissions for select to authenticated using(user_id=auth.uid());
create function public.set_ai_transfer_permission(p_accepted boolean,p_version text) returns void language plpgsql security definer set search_path='' as $$
begin
if auth.uid() is null or p_accepted is null or p_version is distinct from 'draft-v1' then raise exception 'Invalid request' using errcode='42501'; end if;
if p_accepted then raise exception 'AI transfer notice pending approval' using errcode='42501'; end if;
insert into public.ai_transfer_permissions(user_id,notice_version,accepted) values(auth.uid(),p_version,false) on conflict(user_id) do update set accepted=false,updated_at=now();
insert into public.audit_log(actor_id,action,resource_type,resource_id) values(auth.uid(),'withdraw_ai_transfer','ai_transfer_permissions',auth.uid());
end $$;
revoke all on function public.set_ai_transfer_permission(boolean,text) from public,anon;
grant execute on function public.set_ai_transfer_permission(boolean,text) to authenticated;
commit;