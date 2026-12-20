begin;

-- Supabase's default table grants can include privileges that bypass row policies.
revoke all on public.push_devices from public, anon, authenticated;
grant select, insert, update, delete on public.push_devices to authenticated;

commit;
