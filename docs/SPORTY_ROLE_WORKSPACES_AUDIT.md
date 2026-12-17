# H2HFITNESS — Sporty Role Workspaces Audit & Delivery Plan

Audit date: 2026-12-16
Repository: flee2727/gym-app
Base branch: main
Base commit: 75723e3cea3657d1a8138c51af64e88728dab55d
Working branch: feature/sporty-role-workspaces-20261216
Supabase project: mrtetbocgwbihnyuvnjv

## Stage 1 — Current architecture inventory

### Application entry and routing
- mobile/lib/main.dart initializes Supabase, handles h2hfitness://login-callback deep links and starts ProviderScope.
- mobile/lib/app.dart owns GymApp and _AppGate.
- _AppGate streams Supabase auth state, loads profiles.role, then routes owner -> OwnerDashboardScreen, pt/dietitian -> StaffDashboardScreen(role), reception -> ReceptionDashboardScreen, member -> onboarding gate -> MemberTabsScreen.
- AuthScreen is currently a shared email/password login + registration + password reset view. New registrations are assigned the member role; workspace choice must never grant privileges. profiles.role remains authoritative.

### Current screen inventory
- Auth: auth_screen.dart, update_password_screen.dart, auth_repository.dart, auth_providers.dart.
- Onboarding: onboarding_screen.dart, onboarding_repository.dart, onboarding_providers.dart.
- Member: member_tabs_screen.dart, member_home_screen.dart, member_workout_screen.dart, member_nutrition_screen.dart, member_calendar_screen.dart, member_profile_screen.dart, member_notifications_screen.dart.
- PT/dietitian shared staff area: staff_dashboard_screen.dart, staff_dashboard_repository.dart, pt_program_editor_screen.dart, pt_appointments_screen.dart, pt_member_progress_screen.dart, dietitian_plan_editor_screen.dart, dietitian_plan_history_screen.dart, staff_availability_manage_screen.dart.
- Owner: owner_dashboard_screen.dart, owner_operations_screen.dart, owner_membership_screen.dart, owner_staff_management_screen.dart, owner_staff_shifts_screen.dart, owner_gym_settings_screen.dart, owner_insights_screen.dart, group_classes_screen.dart, operations_reports_screen.dart.
- Reception: reception_dashboard_screen.dart, group_attendance_screen.dart.
- Theme: core/theme/app_theme.dart.

### Confirmed current UX issues
- Member navigation currently has five destinations: Home, Workout, Nutrition, Calendar, Profile.
- Staff, owner and reception dashboards are separate screens but do not share a role-specific bottom navigation shell.
- PT and dietitian share one large conditional dashboard; this increases cognitive load and couples role-specific actions.
- Owner and reception dashboards expose many actions in AppBar; these need grouping into task-oriented destinations.
- Existing theme is dark navy + bright lime, which is a suitable sporty direction but needs consistent spacing, typography, surfaces, semantic status colors and reusable components.
- Existing app gate contains generic full-screen loading/error states; improve recoverability without weakening access control.

## Supabase data inventory
Existing public tables include profiles, memberships, membership_packages, checkins, qr_tokens, pt_assignments, exercises, workout_programs, workout_days, workout_items, workout_logs, meals, meal_analyses, water_logs, ai_rules, group_classes, class_bookings, pt_appointments, freeze_requests, announcements, complaints, nutrition_plans, nutrition_plan_items, body_metrics, staff_shifts, staff_leave_requests, staff_availability, notification_outbox, health_forms, consents, contracts and audit_log.
All listed public tables have RLS enabled in the current schema inventory.
Existing edge functions: qr-gateway (active, verify_jwt=false; function must authenticate internally) and meal-analysis (active, verify_jwt=false; function must authenticate internally).
Existing migrations are present through 202612160023_authenticated_table_grants_from_rls, with an additional duplicate-named migration version recorded in the live database. Do not reset or replay production migrations.

## Feature reuse map
- Digital membership card: reuse profiles + memberships + qr_tokens + qr-gateway; do not mint client-generated QR tokens.
- PT/group lesson booking: reuse pt_appointments, staff_availability, group_classes and class_bookings; preserve conflict/capacity enforcement.
- Development center: aggregate existing body_metrics and workout_logs; show only data the member is authorized to see.
- Daily activity center: aggregate workout_logs, meals and water_logs; never fabricate steps/calories/biometrics not collected.
- Achievement/badges: no existing achievement table found; add a small migration with server-validated achievement definitions/awards and restrictive RLS only after reviewing exact schema and security tests.
- AI sports assistant: meal-analysis exists but no general sports-assistant function was found. Do not expose provider secrets in Flutter. A new server-side function needs provider configuration and must avoid diagnosis/treatment advice and avoid transmitting health-form data without explicit consent.

## Supabase security findings
- Existing RLS is enabled across the listed public tables.
- Supabase security advisor currently reports SECURITY DEFINER functions executable by anon/authenticated, plus leaked-password protection disabled. These require function-by-function review; do not mass-revoke because some RPCs are required by app workflows.
- Performance advisor reports multiple permissive policies on several tables; review for equivalence and query plans, but do not alter access behavior casually.
- Current schema includes only two profiles in the project inventory; production-like role coverage is limited. CI/local tests are essential.

## Stages 2–6 implementation plan
1. Finish this inventory and preserve the findings in-repo.
2. Create sporty shared design tokens/components and role-aware login entry selection; actual permissions continue to come from profiles.role. New accounts remain member.
3. Introduce a role workspace shell and simplify each role's primary navigation. Keep PT and dietitian workspaces separate at the presentation layer while reusing their safe shared repositories.
4. Deliver the six requested features by reusing existing data and adding only necessary schema/Edge Function changes with RLS, grants and tests.
5. Validate role boundaries, onboarding, data loading, appointments and booking capacity, QR expiry/single-use, AI authorization and UI states.
6. Run CI (local Supabase migrations/security smoke tests, Flutter analyze, Flutter tests, Android debug APK), then provide artifact and device-test instructions. Do not claim real-device validation without a device run.

## Non-goals and invariants
- Preserve existing data and architecture; no database reset, destructive migration or broad rewrite.
- Never weaken RLS or grant broad table access.
- Do not expose secrets in client code.
- Keep email/password; phone/SMS deferred.
- Keep PT-created individualized workout plans and dietitian-created individualized nutrition plans.
- No generic programs, face recognition, lockers, invite codes, cleaning tasks, complaint photo uploads or owner income/expense/profit reports.
- Health data requires explicit consent and role-appropriate access.
