begin;
-- On a fresh local database, cron may not yet have been enabled.
create extension if not exists pg_cron;
create or replace function h2h_push_private.dispatch(p_dry_run boolean default true)
returns jsonb
language plpgsql security invoker set search_path=''
as $$
declare
  gateway text;
  dispatch_secret text;
  project_url text;
  response h2h_push_private.http_response;
  response_body jsonb;
begin
  if p_dry_run is null then raise exception 'Invalid dispatch mode'; end if;
  -- Avoid provider traffic when no eligible unread delivery exists.
  if not p_dry_run and not exists (
    select 1 from public.notification_outbox n
    join public.push_devices d on d.user_id=n.recipient_id
    left join public.push_deliveries p on p.notification_id=n.id and p.token=d.token
    where n.scheduled_at<=now() and n.scheduled_at>=now()-interval '1 day'
      and n.created_at>=d.updated_at-interval '1 day' and d.updated_at>=now()-interval '30 days'
      and n.read_at is null
      and (p.notification_id is null or (p.delivered_at is null and p.attempts<3 and p.next_try<=now()))
  ) then return jsonb_build_object('skipped',true); end if;
  select max(decrypted_secret) filter(where name='h2h_push_gateway_anon'),
         max(decrypted_secret) filter(where name='h2h_push_dispatch_secret'),
         max(decrypted_secret) filter(where name='h2h_push_project_url')
    into gateway,dispatch_secret,project_url
    from vault.decrypted_secrets where name in ('h2h_push_gateway_anon','h2h_push_dispatch_secret','h2h_push_project_url');
  if gateway is null or length(coalesce(dispatch_secret,''))<32
      or coalesce(project_url,'') !~ '^https://[a-z0-9]{20}\.supabase\.co$' then
    raise exception 'Push scheduler configuration missing';
  end if;
  if not h2h_push_private.http_set_curlopt('CURLOPT_CONNECTTIMEOUT_MS','5000') or
     not h2h_push_private.http_set_curlopt('CURLOPT_TIMEOUT_MS','110000') then
    raise exception 'Push scheduler timeout configuration failed';
  end if;
  select * into response from h2h_push_private.http((
    'POST',project_url||'/functions/v1/push-dispatch',
    array[h2h_push_private.http_header('Authorization','Bearer '||gateway),
      h2h_push_private.http_header('x-push-secret',dispatch_secret),
      h2h_push_private.http_header('x-push-dry-run',p_dry_run::text)],
    'application/json','{}')::h2h_push_private.http_request);
  perform h2h_push_private.http_reset_curlopt();
  if response.status<>200 then raise exception 'Push gateway HTTP failure: %',response.status; end if;
  response_body:=response.content::jsonb;
  if p_dry_run then
    if response_body->'validated' is distinct from 'true'::jsonb or response_body->'delivered' is distinct from '0'::jsonb then
      raise exception 'Push validation failed';
    end if;
    return jsonb_build_object('validated',true,'delivered',0);
  end if;
  return jsonb_build_object('sent',response_body->'sent','failed',response_body->'failed');
exception when others then
  perform h2h_push_private.http_reset_curlopt();
  raise exception 'Push scheduler request failed';
end $$;
revoke all on function h2h_push_private.dispatch(boolean) from public, anon, authenticated;
-- Remain inactive until a real, isolated device delivery test succeeds.
do $$ declare jid bigint; begin
  select cron.schedule('h2h-push-dispatch','* * * * *','select h2h_push_private.dispatch(false);') into jid;
  perform cron.alter_job(jid,active:=false);
  if has_schema_privilege('anon','h2h_push_private','USAGE') or has_schema_privilege('authenticated','h2h_push_private','USAGE')
      or has_function_privilege('anon','h2h_push_private.dispatch(boolean)','EXECUTE')
      or has_function_privilege('authenticated','h2h_push_private.dispatch(boolean)','EXECUTE') then
    raise exception 'Push scheduler privacy boundary failed';
  end if;
end $$;
commit;
