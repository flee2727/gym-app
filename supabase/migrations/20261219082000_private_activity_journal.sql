begin;
-- Keep historical preference and exercise records, but stop client access to
-- the legacy public strength comparison feature.
revoke execute on function public.get_member_strength_leaderboard(uuid,integer) from public, anon, authenticated;
revoke insert, update on public.member_leaderboard_settings from authenticated;
update public.member_leaderboard_settings set show_strength=false where show_strength;
commit;
