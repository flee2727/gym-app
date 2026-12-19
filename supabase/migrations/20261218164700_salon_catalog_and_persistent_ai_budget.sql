-- Add exercise names from the salon reference; preserve existing IDs and logs.
with catalog(name,muscle_group) as (values
  ('Incline Bench Press','Göğüs'),
  ('Decline Bench Press','Göğüs'),
  ('Dumbbell Bench Press','Göğüs'),
  ('Decline Dumbbell Press','Göğüs'),
  ('Pec Deck Butterfly','Göğüs'),
  ('Incline Dumbbell Fly','Göğüs'),
  ('Decline Dumbbell Fly','Göğüs'),
  ('Dip','Göğüs'),
  ('Military Press','Omuz'),
  ('Bent Over Lateral Raise','Omuz'),
  ('Upright Row','Omuz'),
  ('Rear Deltoid Fly','Omuz'),
  ('Pull Up','Sırt'),
  ('Bent Over Barbell Row','Sırt'),
  ('Dumbbell Row','Sırt'),
  ('Dumbbell Shrug','Sırt'),
  ('Deadlift','Sırt'),
  ('Machine High Row','Sırt'),
  ('Wide Grip Lat Pulldown','Sırt'),
  ('Good Morning','Sırt'),
  ('Barbell Curl','Ön kol'),
  ('Dumbbell Curl','Ön kol'),
  ('Concentration Curl','Ön kol'),
  ('Seated Incline Biceps Curl','Ön kol'),
  ('Reverse Curl','Ön kol'),
  ('French Press','Arka kol'),
  ('Triceps Kickback','Arka kol'),
  ('Close Grip Bench Press','Arka kol'),
  ('Cable Rope Pushdown','Arka kol'),
  ('Reverse Grip Triceps Pushdown','Arka kol'),
  ('Overhead Cable Triceps Extension','Arka kol'),
  ('Squat','Bacak'),
  ('Deep Squat','Bacak'),
  ('Lunge','Bacak'),
  ('Single Leg Squat','Kalça'),
  ('Floor Hip Extension','Kalça'),
  ('Bridge Hip Abduction','Kalça'),
  ('Jump Rope','Kardiyo'),
  ('Step Run','Kardiyo'),
  ('High Knee Run','Kardiyo'),
  ('Burpee','Kardiyo'),
  ('Up Down','Kardiyo'),
  ('Jump Over Dumbbell','Kardiyo'),
  ('Dumbbell Cluster','Kardiyo'),
  ('Squat Jack','Kardiyo'),
  ('Kettlebell Swing','Kardiyo'),
  ('Dumbbell Power Snatch','Kardiyo'),
  ('Step Squat','Kardiyo'),
  ('Jump Squat','Kardiyo'),
  ('Air Squat','Kardiyo'),
  ('Half Sit Up','Karın'),
  ('Sit Up','Karın'),
  ('Cross Crunch','Karın'),
  ('Heel Touches','Karın'),
  ('Scissors Kick','Karın'),
  ('Leg Raise','Karın')
)
insert into public.exercises(name,muscle_group)
select c.name,c.muscle_group from catalog c
where not exists (select 1 from public.exercises e where lower(e.name)=lower(c.name));

-- Persistent server-side AI request budget, shared across function instances.
create table if not exists public.ai_request_budget (
  bucket text not null,
  window_start timestamptz not null,
  used integer not null default 0 check (used >= 0),
  primary key(bucket,window_start)
);
alter table public.ai_request_budget enable row level security;
revoke all on public.ai_request_budget from public, anon, authenticated;
grant select,insert,update,delete on public.ai_request_budget to service_role;
create index if not exists ai_request_budget_window_idx on public.ai_request_budget(window_start);

create or replace function public.reserve_ai_request(actor_id uuid)
returns boolean language plpgsql security invoker set search_path=''
as $budget$
declare
  day_start timestamptz := date_trunc('day',now() at time zone 'UTC') at time zone 'UTC';
  minute_start timestamptz := date_trunc('minute',now());
  total integer;
  personal integer;
  recent integer;
begin
  if actor_id is null then return false; end if;
  insert into public.ai_request_budget(bucket,window_start) values ('global-day',day_start)
    on conflict do nothing;
  select used into total from public.ai_request_budget where bucket='global-day' and window_start=day_start for update;
  if total >= 200 then return false; end if;
  insert into public.ai_request_budget(bucket,window_start) values ('user-day:'||actor_id,day_start),('user-minute:'||actor_id,minute_start)
    on conflict do nothing;
  select used into personal from public.ai_request_budget where bucket='user-day:'||actor_id and window_start=day_start for update;
  select used into recent from public.ai_request_budget where bucket='user-minute:'||actor_id and window_start=minute_start for update;
  if personal >= 30 or recent >= 4 then return false; end if;
  update public.ai_request_budget set used=used+1 where (bucket='global-day' and window_start=day_start)
    or (bucket='user-day:'||actor_id and window_start=day_start)
    or (bucket='user-minute:'||actor_id and window_start=minute_start);
  delete from public.ai_request_budget where window_start < day_start - interval '2 days';
  return true;
end;
$budget$;
revoke all on function public.reserve_ai_request(uuid) from public,anon,authenticated;
grant execute on function public.reserve_ai_request(uuid) to service_role;
