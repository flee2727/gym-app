# H2HFITNESS — update checkpoint

Baseline: f3de978d3ca08a8a315d97fef2910b8e0969a983 (36 passing Flutter tests and debug APK).

## Phase 1 (CI passed on 07ebfbee8a264354e54427c10d878aa5aa2bf779, 37 Flutter tests)

- Nutrition: correct member-side active PT authorization without broadening staff access; test assigned and unassigned members and cross-account inserts. No automatic calorie analysis on meal logging.
- Water: local calendar-day bounds, explicit loading/error state, prevent duplicate taps.
- Health Connect (Android): inspect existing OS grants on screen open and resume, avoid repeatedly prompting; distinguish temporary failures from missing grants.
- Profile: Turkish member label, compact account/security section, mounted check on profile loading.
- Profile workout history: group by day and exercise identity, summarize equal repetitions, expand individual sets; regression test.

## Phase 2 (implementation, pending CI verification)

- APK release intentionally deferred: automatic pushes still run security and Flutter checks; APK only on explicit manual build request after all remaining work is finished.
- Workout display: active versus archived plans, nested weekday sections and muscle-group headings, a single nested query instead of individual requests per plan; prevent logging against archived plans, and use settled dialog to avoid premature controller disposal.
- Notification inbox: unread-only and category filters, accessible retry state, refresh waits for completion; regression tests for category mapping and program grouping.
- Monthly workout and nutrition periods: new database-generated inclusive end dates, current/archive views, and assigned workout log checks for current date and ownership. Legacy explicit nutrition end dates retained. Monthly dietitian weekday planning and staff-side date display still require work. Notification delivery and device testing remain unfinished.
- Announcement prompt: on home entry, show most recent unread published announcement and save acknowledgement per account; list remains below. New scoped receipt table and isolation tests; migration not yet deployed or verified in CI.
- Staff applications: verified member account can request PT, dietitian or reception role without active gym membership; owner review is atomic with existing audited role-grant procedure; pending duplicate prevention, rejection, and role revocation tests. Entry links from onboarding, expired membership, profile and owner staff management. CI and hosted verification pending. Applicants must sign in again after approval. Onboarding completion now rechecks membership before opening member dashboard.
- Strength League redesign: private calendar and grouped activity history instead of comparing lifting loads; old ranking RPC client access revoked and opt-in sharing disabled while retaining historical records. Pending CI and device testing.
- Health: web/desktop no longer invoke mobile Health APIs; Apple Health setup preference scoped per account and restored without claiming permission status; missing values show unavailable instead of fabricated zero. Physical iOS/Android test and staff-sharing consent flow still pending.
- Desktop: owner/reception root dashboards have a wide-screen navigation rail with the same existing role routes and a layout regression test. CI now checks web compilation without publishing; deployment and complete desktop acceptance remain pending.
- Management history: owner-only UI displays actor, time and categorized audit entries without raw JSON. New private trigger logs announcement, shift and staff review changes; explicit denial of client log mutations. Other operations still need audit coverage review.
- Staff calendar: unified weekly view for shift, approved leave, classes and pending/confirmed appointments; fixed ambiguous profile joins on shift management. Database serializes same-staff changes and rejects overlaps while allowing classes within a shift; SQL tests added. Concurrent integration tests and device verification still pending.
- Activity sharing: member-controlled, separate opt-in for steps; deliberate publication of today's reading, server-derived publication time, only assigned PT/dietitian and owner may see it. Revocation immediately removes staff access and renewed permission does not expose old data. No calorie or body measurement sharing added. CI and device tests pending.
- Offline workouts: opt-in only on native devices, account-scoped private app preferences, cached public exercise catalogue and stable UUIDs with idempotent insert retries; explicit discard on disabling. Group manual history by day/movement. Local preference storage is not app-level encrypted; no health or body data is buffered. Reconnection/device and CI tests pending.
- Nutrition weekdays: weekly daily/individual-day meal sections, monthly validity and archives in member and dietitian views. New assignments enqueue private notifications for their members. New meal plan entries no longer request calorie/macronutrient targets; legacy data retained in DB. Workout history grouping also used in the growth hub and profile date filters. Pending CI and real delivery verification.
- Body measurement controls: adult eligibility is trusted-backend-only, protected birth date must establish adulthood, explicit member-controlled consent required before staff can read/add; existing weight comparison chart removed. Owner, reception and authorized PT/dietitian entry links added. No self-verification path. Real-world verification service not integrated, so this feature remains locked for unverified accounts, and no new measurements can be recorded for them. CI pending.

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
