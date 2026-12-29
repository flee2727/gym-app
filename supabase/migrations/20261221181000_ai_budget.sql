-- Database quota used by the AI Edge Functions.
begin;

create table if not exists public.ai_request_budget (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  window_started_at timestamptz not null default now(),
  request_count integer not null default 0 check (request_count >= 0),
  updated_at timestamptz not null default now()
);
alter table public.ai_request_budget enable row level security;
revoke all on public.ai_request_budget from public, anon, authenticated;
grant select, insert, update on public.ai_request_budget to service_role;

drop function if exists public.reserve_ai_request(uuid, integer);
drop function if exists public.reserve_ai_request(uuid);

create function public.reserve_ai_request(
  actor_id uuid,
  hourly_limit integer default 30
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  allowed boolean;
  safe_limit integer := greatest(1, least(coalesce(hourly_limit, 30), 120));
begin
  if (select auth.role()) is not null and (select auth.role()) <> 'service_role' then
    raise exception 'Service role required' using errcode = '42501';
  end if;
  if actor_id is null
     or not exists (select 1 from public.profiles p where p.id = actor_id) then
    raise exception 'Profile required' using errcode = '22023';
  end if;

  insert into public.ai_request_budget(user_id, window_started_at, request_count, updated_at)
  values (actor_id, now(), 1, now())
  on conflict (user_id) do update
    set request_count = case
          when public.ai_request_budget.window_started_at < now() - interval '1 hour' then 1
          else public.ai_request_budget.request_count + 1
        end,
        window_started_at = case
          when public.ai_request_budget.window_started_at < now() - interval '1 hour' then now()
          else public.ai_request_budget.window_started_at
        end,
        updated_at = now()
  returning request_count <= safe_limit into allowed;

  return allowed;
end;
$$;
revoke all on function public.reserve_ai_request(uuid, integer) from public, anon, authenticated;
grant execute on function public.reserve_ai_request(uuid, integer) to service_role;

commit;
