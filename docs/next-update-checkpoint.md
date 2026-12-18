# H2HFITNESS — update checkpoint

Baseline: f3de978d3ca08a8a315d97fef2910b8e0969a983 (36 passing Flutter tests and debug APK).

## Phase 1 (implementation, pending CI verification)

- Nutrition: correct member-side active PT authorization without broadening staff access; test assigned and unassigned members and cross-account inserts. No automatic calorie analysis on meal logging.
- Water: local calendar-day bounds, explicit loading/error state, prevent duplicate taps.
- Health Connect (Android): inspect existing OS grants on screen open and resume, avoid repeatedly prompting; distinguish temporary failures from missing grants.
- Profile: Turkish member label, compact account/security section, mounted check on profile loading.
- Profile workout history: group by day and exercise identity, summarize equal repetitions, expand individual sets; regression test.

## Remaining scope (not yet complete)

1. Adult-only optional body measurements with explicit consent, scoped staff permissions and audit trail; no appearance scoring.
2. Staff applications: pending approval, owner review, no self-granted role, rejection and revocation, tests.
3. Monthly workout programs: dates, week/day labels, muscle-group sections, archives, notifications.
4. Monthly dietitian plans: dates, weekly schedule, archives; no calorie/weight goals for minors.
5. Announcement modal on entry with per-user read receipt and persistent announcement list.
6. Strength League redesign centered on personal participation and safe activity, not load competitions for minors.
7. Health integration: supported non-weight-focused device metrics, separate opt-in sharing, scoped staff access, revocation, no minor calorie tracking.
8. Nutrition: finish polished meal/water screen; verify records on device, date filtering and edit/delete boundaries.
9. Profile: complete layout polish, apply grouped history throughout, filters.
10. Phone first with email alternative: verify SMS provider, delivery, limits and existing account linking; do not enable paid services without approval.
11. Health connection persistence: complete Apple Health handling, Android device verification and permission revocation/reauth tests.
12. Desktop administration: responsive authorized owner/reception routes, same backend; test web compatibility.
13. Admin audit history: server-derived actor, action, timestamp, immutable logs and permission tests.
14. Offline workout records: user-scoped queue, safe persistence, idempotency and retry/conflict tests.
15. Notification center: categories, read state, reminders and delivery validation.
16. Staff calendar: shifts, leave, lessons, appointments and concurrency-safe conflict checks.

## Release gates

- Run existing Supabase security SQL and Auth smoke tests plus new tests. Hosted rate limiting remains independently unverified.
- Run Flutter analyze and all tests. Build a new debug APK and verify its artifact exists.
- Real device and hosted migration verification are distinct from CI; do not claim they have passed without evidence.
- Keep live schema unchanged until validated migration is explicitly deployed. No secrets in source or commits.
