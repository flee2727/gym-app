-- Stage 19: freeze approvals extend membership and block check-in during approved dates.
begin;

-- Membership and freeze state changes must pass through audited server RPCs.
revoke insert, update, delete on public.memberships from authenticated;
revoke update on public.freeze_requests from authenticated;

create or replace function public.owner_review_freeze_request(target_request uuid, approve_request boolean)
returns void
language plpgsql
security definer
set search_path=''
as $$
declare
  request_row public.freeze_requests%rowtype;
  membership_row public.memberships%rowtype;
  allowed_days integer;
  freeze_days integer;
  freeze_start timestamptz;
  freeze_end timestamptz;
  next_status public.freeze_request_status;
  local_day date:=(now() at time zone 'Europe/Istanbul')::date;
begin
  if (select auth.uid()) is null or not public.is_owner() then
    raise exception 'Owner role required' using errcode='42501';
  end if;
  select * into request_row from public.freeze_requests
  where id=target_request for update;
  if not found then raise exception 'Freeze request not found'; end if;
  if approve_request is null then raise exception 'Approval decision is required'; end if;
  if request_row.status<>'pending'::public.freeze_request_status then
    raise exception 'Freeze request has already been reviewed';
  end if;

  perform pg_advisory_xact_lock(hashtextextended('freeze:'||request_row.member_id::text,0));

  next_status:=case when approve_request then 'approved'::public.freeze_request_status
                    else 'rejected'::public.freeze_request_status end;

  if approve_request then
    if request_row.starts_on<local_day then raise exception 'Past freeze dates cannot be approved'; end if;
    freeze_days:=request_row.ends_on-request_row.starts_on+1;
    select gs.freeze_limit_days into allowed_days
    from public.gym_settings gs order by gs.created_at limit 1;
    if allowed_days is null or freeze_days>allowed_days then
      raise exception 'Requested freeze period exceeds the gym freeze limit';
    end if;
    freeze_start:=request_row.starts_on::timestamp at time zone 'Europe/Istanbul';
    freeze_end:=(request_row.ends_on+1)::timestamp at time zone 'Europe/Istanbul';

    select m.* into membership_row
    from public.memberships m
    where m.member_id=request_row.member_id
      and m.status='active'::public.membership_status
      and m.starts_at<=freeze_start
      and m.ends_at>=freeze_end
    order by m.ends_at desc
    limit 1
    for update;
    if not found then
      raise exception 'An active membership must cover the complete freeze period';
    end if;

    if exists(
      select 1 from public.freeze_requests f
      where f.member_id=request_row.member_id
        and f.id<>target_request
        and f.status='approved'::public.freeze_request_status
        and f.starts_on<=request_row.ends_on
        and f.ends_on>=request_row.starts_on
    ) then
      raise exception 'Approved freeze periods cannot overlap';
    end if;

    update public.memberships
       set ends_at=ends_at+make_interval(days=>freeze_days)
     where id=membership_row.id;
  end if;

  update public.freeze_requests
     set status=next_status,
         reviewed_by=(select auth.uid()),
         reviewed_at=now()
   where id=target_request;

  insert into public.audit_log(actor_id,action,resource_type,resource_id,details)
  values((select auth.uid()),'review','freeze_request',target_request,
    jsonb_build_object('member_id',request_row.member_id,'status',next_status,
      'starts_on',request_row.starts_on,'ends_on',request_row.ends_on));
end;
$$;


create or replace function public.enqueue_freeze_review_notification()
returns trigger language plpgsql security definer set search_path=''
as $$
begin
  if old.status is distinct from new.status and new.status in (
    'approved'::public.freeze_request_status,
    'rejected'::public.freeze_request_status
  ) then
    insert into public.notification_outbox(recipient_id,event_type,title,body,dedupe_key)
    values(
      new.member_id,
      'freeze_request_status',
      'Üyelik dondurma talebi',
      case when new.status='approved'::public.freeze_request_status
        then 'Üyelik dondurma talebin onaylandı.'
        else 'Üyelik dondurma talebin reddedildi.' end,
      'freeze-review:'||new.id::text||':'||new.status::text
    ) on conflict(dedupe_key) do nothing;
  end if;
  return new;
end;
$$;

create trigger freeze_request_notification
after update of status on public.freeze_requests
for each row execute function public.enqueue_freeze_review_notification();

create or replace function public.reception_checkin(target_member uuid)
returns uuid language plpgsql security definer set search_path=''
as $$
declare created_id uuid; local_day date:=(now() at time zone 'Europe/Istanbul')::date;
begin
  if (select auth.uid()) is null
     or (public.current_app_role() is distinct from 'reception'::public.app_role and not public.is_owner()) then
    raise exception 'Reception or owner role required' using errcode='42501';
  end if;
  if not exists(select 1 from public.profiles p where p.id=target_member and p.role='member'::public.app_role) then
    raise exception 'Member account not found';
  end if;
  if exists(select 1 from public.freeze_requests f
    where f.member_id=target_member and f.status='approved'::public.freeze_request_status
      and local_day between f.starts_on and f.ends_on) then
    raise exception 'Membership is frozen for the selected date';
  end if;
  if not exists(select 1 from public.memberships m
    where m.member_id=target_member and m.status='active'::public.membership_status
      and m.starts_at<=now() and m.ends_at>now()) then
    raise exception 'No valid active membership';
  end if;
  insert into public.checkins(member_id) values(target_member) returning id into created_id;
  return created_id;
end;
$$;

revoke all on function public.owner_review_freeze_request(uuid,boolean) from public;
grant execute on function public.owner_review_freeze_request(uuid,boolean) to authenticated;
revoke all on function public.reception_checkin(uuid) from public;
grant execute on function public.reception_checkin(uuid) to authenticated;

commit;
