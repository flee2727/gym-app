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
- Nutrition journal: date picker, historical day filters, meal corrections and deletions, water-record removal and simple summary; active-PT ownership policies and cross-account deletion tests. Actual device verification pending.
- Authentication: email/password only. Phone login and linking screens, build flag, provider fixtures and local phone verification tests removed on user request. Existing contact phone fields retained; hosted provider setting must be checked independently.

## Release checklist (implementation vs verification)

1. Adult measurement UI and permission gate implemented; independently verified adult enrollment service not integrated. Remains locked until verified and opted in.
2. Staff applications implemented; CI and actual account approval/revocation verification pending.
3. Monthly workout dates, day/muscle sections, archive and notification creation implemented; device/CI pending.
4. Monthly dietitian weekly plan and archive implemented; device/CI pending.
5. Announcement acknowledgement and persistent list implemented; device/CI pending.
6. Private activity journal replacement for strength comparison implemented; device/CI pending.
7. Revocable step sharing implemented; other optional device metrics not included, no calorie tracking. Device/CI pending.
8. Meal/water journal date filters and correction controls implemented; device/CI pending.
9. Profile and workout grouping improved, time filters implemented; visual acceptance pending.
10. Email/password only retained; phone authentication removed at the user’s request. Email recovery, account isolation and rate-limit tests retained. Hosted settings verification pending.
11. Android restores OS grants, Apple restores per-account setup only; physical-device permission revoke/re-auth tests pending.
12. Responsive owner/reception dashboards implemented; web build check added, hosted deployment and desktop acceptance pending.
13. Owner audit UI and immutable client boundary implemented; coverage review and testing pending.
14. Opt-in offline manual workout queue implemented; local preference storage not app-level encrypted, no health data; device/reconnection tests pending.
15. Notification categories/read filters and program assignment notifications implemented; reminder scheduling and real push delivery unverified.
16. Unified staff calendar and conflict checks implemented; simultaneous transaction/device tests pending.

17. Premium Monochrome member profile redesign (partial implementation; CI/device verification pending): personal tab now includes a real membership summary and refreshes profile after save; remaining redesign pending: compact identity header with optional circular avatar and edit action; real membership status and remaining days in a compact card; grouped icon-led personal information, workout history, health connection, appointments, notification settings, security/privacy, appearance and support; separate sign-out and account deletion controls with confirmation; technical metadata excluded from the main profile; responsive layouts with Turkish long-label, text-scale, narrow-screen and no-overflow tests. Preserve all existing role and account actions. Original H2HFITNESS styling, not a copy of the reference app.

18. Circular health activity summary (implementation added, CI/device verification pending): after permission/setup, display actual daily step reading in an original H2HFITNESS multicolor ring group with approved vivid pink/cyan/lime palette, consistent tabular numerals, Turkish digit formatting and compact aligned metric rows, distinguish zero vs missing readings, show last reading time, refresh/recheck permissions, and responsive accessibility tests. Optional separately authorized latest distance and resting-heart-rate readings are read on-device. The arcs identify available readings rather than goals. No calorie/BMR tracking, exercise targets, or invented data. Android read-permission manifest and privacy notice updated. Device and CI verification pending.

## Release gates

- Run existing Supabase security SQL and Auth smoke tests plus new tests. Hosted rate limiting remains independently unverified.
- Run Flutter analyze, all tests and the web compatibility check. Only after the remaining features and release checks are complete may an APK be built via explicit manual workflow dispatch. The current update has no new APK.
- Real device and hosted migration verification are distinct from CI; do not claim they have passed without evidence.
- Keep live schema unchanged until validated migration is explicitly deployed. No secrets in source or commits.

## 19 December follow-up
- Fixed narrow-screen / large accessibility text overflow on health card; CI for commit b201384 succeeded.
- Premium identity header with editable name/contact, initials fallback, optional Android image picker and photo removal. Photo stored on-device in account-scoped preferences (not app-level encrypted or synced). Native picker/device verification still pending.
- Notification inbox listens for recipient-scoped inserts/updates, with foreground refresh fallback. Member and owner bells display unread count and a generic foreground arrival message. Hosted realtime and 15-minute membership reminder schedule enabled; job execution, end-to-end delivery and background OS push have not been verified. No external push service credentials are configured.
- Older hosted measurement schema lacks the verified eligibility and consent gates; protective migration removes all client access until the gates exist. Existing data retained; no self-verification route.
- Added manual main-only Pages release workflow with all CI checks and hosted privacy preflight, using public client configuration only in the web build. Pages publishing source and protected environment remain unverified; web has not been published. No new APK.

## Authorized test APK
- User approved a debug APK after tests. The feature branch may now trigger a single requested build by an explicit commit marker; Supabase checks, Flutter analysis/tests, web compilation, and build-key validation must succeed first. No production release or hosted web deployment is triggered.

## Expanded device activity permissions
- User-selectable, account-scoped read categories: steps, latest distance, resting heart rate, latest heart rate, latest sleep record, and latest workout record. No calorie, weight, location, or medical-record permissions. OS permission status checked per type on Android; iOS read status is intentionally unavailable. No data targets or comparisons, no additional server sharing.
- Circular availability tracks for six readings, missing values shown as dashes, sleep record labeled separately from nightly total, workout shows latest recorded time. Grants and data availability still require real-device verification; Android permissions/notice updated, iOS native runner not built here.
- Remaining earlier requested work: PT booking and program loading investigation, role-based staff calendar visibility, profile simplification, removal of member density / applications, original splash, participation-only community redesign. Not yet implemented by this checkpoint.

## Booking, profiles and startup follow-up
- Program load no longer requests the missing hosted workout_programs.ends_on column. Inclusive calendar-month period calculated to match the generated SQL column; home program filter uses the same calculation.
- Member PT requests select 60-minute candidate slots from published availability and assignment dates; backend remains authoritative. Human-readable errors, note limit, Türkiye timezone.
- Role-only team weekly calendar RPC applied to hosted project; explicit anonymous deny verified. PT can plan own assigned member only; staff other than responsible PT/owner/reception receive anonymized busy appointment labels and no private notes. Additional SQL and widget tests pending.
- Removed member profile top tab bar and member-side staff application entry points; existing profile sections linked as individual pages. Removed member occupancy UI and its redundant RPC. Parallelized onboarding reads and dashboard requests; splash animation overlaps startup, no artificial delay. Exact slogan: EN İYİSİNİN BİR İYİSİ.
- Live and real-device end-to-end tests, startup timing and remaining community/league redesign not yet verified/implemented.

## Community, staff calendar and desktop management follow-up
- Replaced the private exercise journal in the Güç Ligi route with a voluntary event list and own RSVP filter using existing community tables; no exercise/weight rankings or public participant lists. There is no points/streak or season competition.
- Calendar offers day/week/month, category and staff-name filters, time-ordered day cards, expanded detail dialog, and a seven-column wide layout. Owner sees PT check-in status from existing presence records (not inferred attendance); administrator can open existing appointment management, confirm/cancel or mark complete. PTs retain own scheduling only. Date/time editing and a proportional time-axis grid are not implemented; filters group identical staff names.
- Desktop owner uses persistent navigation for overview, memberships, operations, staff, calendar and audit on wide windows; mobile routes unchanged. Web release remains blocked by the existing hosted privacy preflight: eligibility/consent and verified policies are missing. No protective gate removed, no public deployment attempted. CI and device tests pending.

## Monthly program terminology and service-plan month view
- The member, trainer and owner program entry points now say monthly. Workout period remains one calendar month from assignment, with the existing weekday editor.
- Service appointments use a calendar-month view backed by existing weekly service-plan rows. Monthly template saves all previously unplanned overlapping weeks in one insert, clipping days to the selected calendar month. Existing rows (including cross-month weeks) are not overwritten; each existing week can be edited individually. No migration or permission changes. 

## Private avatar sync, push preparation and health connection
- Added private Storage avatar migration and optional authorized staff sharing, member upload/remove controls and staff-list avatars. Hosted bucket/anonymous denial checked; real photo upload/download and consent roundtrip pending.
- Added device-scoped FCM opt-in, token rotation, sign-out cleanup, sender-only delivery queue with retry lease, generic push sender and public build configuration inputs. No Firebase account credentials or trusted scheduler available; real delivery remains inactive until configured and tested. Android only; iOS APNs pending.
- Health per-account default now requests explicit selection, Android partial permission results rechecked, added disconnect and parallel metric reads. Real Health Connect/HealthKit testing pending.
- Web deployment preflight is still blocked; no privacy gates removed. See push-and-avatar-configuration.md.
