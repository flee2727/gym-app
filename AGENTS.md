# H2HFITNESS repository guide

## Layout

- `mobile/` Flutter app (package name `gym_app`).
- `admin-web/` static admin console.
- `supabase/migrations/` ordered SQL migrations; `supabase/tests/` psql security tests.
- `supabase/functions/` Deno edge functions (`meal-analysis`, `sports-assistant`, `owner-assistant`, `push-delivery`).

## Verification commands

```bash
cd mobile
flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings
flutter test --no-pub
```

SQL tests require a disposable database with migrations applied. With the Supabase CLI:

```bash
supabase start
supabase db reset
eval "$(supabase status -o env)"
psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/security_boundary_smoke.sql
psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/rls_role_matrix_test.sql
# Upgrade path: mutates a disposable DB into the verified live drift shape,
# applies 20261222090000, and compares the result with a clean install.
psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/live_schema_drift_upgrade_test.sql
```

The tests set both `request.jwt.claim.sub` and `request.jwt.claims`. Supabase's
`auth.uid()` reads the JSON `request.jwt.claims`, so only setting the legacy
per-claim setting makes every role-switched test fail with a null user.

## Security invariants

- Health data access requires `public.has_current_health_consent(member)`.
- Verified minors are excluded from health consent, AI transfer and measurement
  eligibility until a reviewed minor flow exists.
- `owner_get_health_form` is the only owner path to health answers and writes an
  audit row.
- AI budget (`reserve_ai_request`) and push dispatch claims
  (`claim_due_notifications`) are service-role only.
- Push registration requires the per-install `device_id`; never reintroduce a
  token-only registration overload.
- Live schema drift is repaired with a new forward-only migration, never by
  editing an applied one. The repair must preserve counters, archive rows it
  cannot attribute instead of deleting them, and re-assert the RLS, grant and
  adult/consent boundaries it touches.
- AI budget RPCs use the `actor_id` parameter name expected by the edge
  functions; keep `reserve_ai_request(uuid, integer)` service-role only.
