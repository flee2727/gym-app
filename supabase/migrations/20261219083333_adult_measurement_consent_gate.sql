begin;
-- Eligibility is populated only by an independently verified, trusted backend.
-- Neither members nor salon-role clients may create or change eligibility.
create table public.adult_measurement_eligibility (
  member_id uuid primary key references public.profiles(id) on delete cascade,
  verified_at timestamptz not null default now()
);
alter table public.adult_measurement_eligibility enable row level security;
revoke all on public.adult_measurement_eligibility from public,anon,authenticated;
grant select on public.adult_measurement_eligibility to authenticated;
grant select,insert,update,delete on public.adult_measurement_eligibility to service_role;
create policy adult_measurement_eligibility_self on public.adult_measurement_eligibility for select to authenticated using(member_id=(select auth.uid()));

create table public.measurement_consent (
  member_id uuid primary key references public.profiles(id) on delete cascade,
  allowed boolean not null default false,
  updated_at timestamptz not null default now()
);
alter table public.measurement_consent enable row level security;
revoke all on public.measurement_consent from public,anon,authenticated;
grant select on public.measurement_consent to authenticated;
grant insert(member_id,allowed),update(member_id,allowed) on public.measurement_consent to authenticated;
create trigger measurement_consent_updated before update on public.measurement_consent for each row execute function public.set_updated_at();

create function h2h_audit_private.verified_adult_measurements(target_member uuid)
returns boolean language sql stable security definer set search_path='' as $$
 select (select auth.uid()) is not null and (target_member=(select auth.uid()) or public.is_owner() or public.current_app_role()='reception' or (public.current_app_role() in ('pt','dietitian') and public.has_active_assignment(target_member,array['pt','dietitian']::public.app_role[]))) and exists(
  select 1 from public.adult_measurement_eligibility e join public.profiles p on p.id=e.member_id
  where e.member_id=target_member and p.role='member'::public.app_role
    and p.birth_date is not null and p.birth_date <= (current_date-interval '18 years')::date
 );
$$;
revoke all on function h2h_audit_private.verified_adult_measurements(uuid) from public,anon,authenticated;
grant usage on schema h2h_audit_private to authenticated;
grant execute on function h2h_audit_private.verified_adult_measurements(uuid) to authenticated;

create policy measurement_consent_read on public.measurement_consent for select to authenticated using (
  member_id=(select auth.uid()) or (allowed and h2h_audit_private.verified_adult_measurements(member_id) and (
    public.is_owner() or public.current_app_role()='reception' or (public.current_app_role() in ('pt','dietitian') and public.has_active_assignment(member_id,array['pt','dietitian']::public.app_role[]))
  ))
);
create policy measurement_consent_insert on public.measurement_consent for insert to authenticated with check (
  member_id=(select auth.uid()) and h2h_audit_private.verified_adult_measurements(member_id)
);
create policy measurement_consent_update on public.measurement_consent for update to authenticated
using(member_id=(select auth.uid())) with check(member_id=(select auth.uid()) and (not allowed or h2h_audit_private.verified_adult_measurements(member_id)));

drop policy body_metrics_read_member_or_assigned_pt on public.body_metrics;
drop policy body_metrics_member_insert on public.body_metrics;
drop policy body_metrics_pt_insert on public.body_metrics;
drop policy body_metrics_member_or_pt_update on public.body_metrics;
create policy body_metrics_verified_read on public.body_metrics for select to authenticated using (
  h2h_audit_private.verified_adult_measurements(member_id) and (member_id=(select auth.uid()) or (
    (public.is_owner() or public.current_app_role()='reception' or (public.current_app_role() in ('pt','dietitian') and public.has_active_assignment(member_id,array['pt','dietitian']::public.app_role[])))
    and exists(select 1 from public.measurement_consent c where c.member_id=body_metrics.member_id and c.allowed)
  ))
);
create policy body_metrics_verified_staff_insert on public.body_metrics for insert to authenticated with check (
  recorded_by=(select auth.uid()) and h2h_audit_private.verified_adult_measurements(member_id)
  and (public.is_owner() or public.current_app_role()='reception' or (public.current_app_role() in ('pt','dietitian') and public.has_active_assignment(member_id,array['pt','dietitian']::public.app_role[])))
  and exists(select 1 from public.measurement_consent c where c.member_id=body_metrics.member_id and c.allowed)
);
revoke update,delete,truncate on public.body_metrics from authenticated;
grant select,insert on public.body_metrics to authenticated;
create trigger audit_measurement_insert after insert on public.body_metrics for each row execute function h2h_audit_private.log_admin_change();
commit;
