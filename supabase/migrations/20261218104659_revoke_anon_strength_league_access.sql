-- Remove Supabase default PUBLIC/anon table grants from the opt-in strength league.
-- RLS policies are for authenticated members only; anon must have no table privileges.
begin;

revoke all privileges on table public.member_leaderboard_settings from anon, public;

commit;
