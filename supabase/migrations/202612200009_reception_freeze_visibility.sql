-- Reception must be able to see approved freezes so the check-in UI does not
-- offer a check-in that the server-side RPC will reject.
begin;

drop policy if exists freeze_read_reception on public.freeze_requests;
create policy freeze_read_reception on public.freeze_requests
for select to authenticated
using (
  public.current_app_role() = 'reception'::public.app_role
  and status = 'approved'::public.freeze_request_status
);

commit;
