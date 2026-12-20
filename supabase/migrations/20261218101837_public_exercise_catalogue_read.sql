-- The exercise catalogue contains public instructional metadata only.
-- Allow the app's public catalogue client (anon role) to read it; RLS
-- continues to block all writes for anon. Authenticated access is unchanged.
grant select on table public.exercises to anon;

drop policy if exists exercises_read_anon on public.exercises;
create policy exercises_read_anon
on public.exercises
for select
to anon
using (true);
