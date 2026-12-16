# Supabase security tests

The migration establishes RLS and audited health-form access. Before production:
- Add pgTAP tests for every table/role/action matrix.
- Test as member A, member B, assigned/unassigned PT, assigned/unassigned dietitian,
  owner and reception.
- Assert owner cannot SELECT messages (when that table is introduced).
- Assert owner cannot SELECT health_forms directly and audited RPC writes audit_log.
- Assert anonymous users cannot access application data.
- Run tests against a disposable local Supabase database, never production.

No test claims are made until these cases are implemented and executed.
