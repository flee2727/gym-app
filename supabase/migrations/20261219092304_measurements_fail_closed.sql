-- Safety backstop for older hosted installations: disable client access until
-- verified adult eligibility and consent policies are present.
begin;
do $$
begin
  if to_regclass('public.adult_measurement_eligibility') is null
    or to_regclass('public.measurement_consent') is null
    or not exists(select 1 from pg_policies where schemaname='public'
      and tablename='body_metrics' and policyname='body_metrics_verified_read')
    or not exists(select 1 from pg_policies where schemaname='public'
      and tablename='body_metrics' and policyname='body_metrics_verified_staff_insert')
  then
    revoke all on public.body_metrics from public,anon,authenticated;
  end if;
end $$;
commit;
