# Key page dependencies
Local Dart import/export/part graph; repeated nodes referenced once per entry. External SDK/packages omitted.

## Login
Entry: mobile/lib/features/auth/auth_screen.dart
Context: App gate, email sign-in and links
Dependencies:
- mobile/lib/core/theme/app_theme.dart
- mobile/lib/core/widgets/premium_widgets.dart
  - mobile/lib/core/theme/app_theme.dart (already expanded)
- mobile/lib/features/auth/auth_providers.dart
  - mobile/lib/features/auth/auth_repository.dart
- mobile/lib/features/member/member_sport_features_screen.dart
  - mobile/lib/core/theme/app_theme.dart (already expanded)
  - mobile/lib/core/widgets/settled_dialog.dart
  - mobile/lib/features/member/workout_history_data.dart
  - mobile/lib/features/member/member_calendar_screen.dart
    - mobile/lib/core/widgets/settled_dialog.dart (already expanded)
    - mobile/lib/core/theme/app_theme.dart (already expanded)
    - mobile/lib/features/member/staff_availability_screen.dart
  - mobile/lib/features/member/member_nutrition_screen.dart
    - mobile/lib/core/theme/app_theme.dart (already expanded)
  - mobile/lib/features/member/member_strength_league_screen.dart
    - mobile/lib/core/theme/app_theme.dart (already expanded)
  - mobile/lib/features/member/pt_messaging_screen.dart
    - mobile/lib/core/theme/app_theme.dart (already expanded)
    - mobile/lib/features/member/chat_order.dart
  - mobile/lib/features/member/health_activity_service.dart
  - mobile/lib/features/member/membership_summary_card.dart
    - mobile/lib/core/theme/app_theme.dart (already expanded)
    - mobile/lib/features/member/membership_countdown.dart
  - mobile/lib/core/widgets/premium_widgets.dart (already expanded)
- mobile/lib/features/member/member_pricing_screen.dart (already expanded)
- mobile/lib/features/demo/demo_mode_screen.dart (already expanded)

## Member home
Entry: mobile/lib/features/member/member_home_screen.dart
Context: MemberTabsScreen; compact membership and attendance
Dependencies:
- mobile/lib/core/theme/app_theme.dart
- mobile/lib/features/auth/auth_providers.dart
  - mobile/lib/features/auth/auth_repository.dart
- mobile/lib/features/member/member_dashboard_provider.dart
  - mobile/lib/features/member/member_dashboard_repository.dart
- mobile/lib/features/member/membership_summary_card.dart
  - mobile/lib/core/theme/app_theme.dart (already expanded)
  - mobile/lib/features/member/membership_countdown.dart
- mobile/lib/core/widgets/premium_widgets.dart
  - mobile/lib/core/theme/app_theme.dart (already expanded)
- mobile/lib/features/member/member_attendance_action.dart
  - mobile/lib/core/theme/app_theme.dart (already expanded)
- mobile/lib/features/member/member_notifications_screen.dart
- mobile/lib/features/member/member_sport_features_screen.dart
  - mobile/lib/core/theme/app_theme.dart (already expanded)
  - mobile/lib/core/widgets/settled_dialog.dart
  - mobile/lib/features/member/workout_history_data.dart
  - mobile/lib/features/member/member_calendar_screen.dart
    - mobile/lib/core/widgets/settled_dialog.dart (already expanded)
    - mobile/lib/core/theme/app_theme.dart (already expanded)
    - mobile/lib/features/member/staff_availability_screen.dart
  - mobile/lib/features/member/member_nutrition_screen.dart
    - mobile/lib/core/theme/app_theme.dart (already expanded)
  - mobile/lib/features/member/member_strength_league_screen.dart
    - mobile/lib/core/theme/app_theme.dart (already expanded)
  - mobile/lib/features/member/pt_messaging_screen.dart
    - mobile/lib/core/theme/app_theme.dart (already expanded)
    - mobile/lib/features/member/chat_order.dart
  - mobile/lib/features/member/health_activity_service.dart
  - mobile/lib/features/member/membership_summary_card.dart (already expanded)
  - mobile/lib/core/widgets/premium_widgets.dart (already expanded)
- mobile/lib/features/member/member_workout_screen.dart
  - mobile/lib/core/theme/app_theme.dart (already expanded)
- mobile/lib/features/staff/weekly_service_plan_screen.dart
- mobile/lib/features/member/member_exercise_log_screen.dart
  - mobile/lib/core/theme/app_theme.dart (already expanded)
  - mobile/lib/core/widgets/premium_widgets.dart (already expanded)
  - mobile/lib/core/widgets/settled_dialog.dart (already expanded)
  - mobile/lib/features/member/workout_history_data.dart (already expanded)
- mobile/lib/features/member/member_nutrition_screen.dart (already expanded)
- mobile/lib/features/member/pt_messaging_screen.dart (already expanded)

## Movement library
Entry: mobile/lib/features/member/member_sport_features_screen.dart
Context: Member home / growth, MovementLibraryScreen
Dependencies:
- mobile/lib/core/theme/app_theme.dart
- mobile/lib/core/widgets/settled_dialog.dart
- mobile/lib/features/member/workout_history_data.dart
- mobile/lib/features/member/member_calendar_screen.dart
  - mobile/lib/core/widgets/settled_dialog.dart (already expanded)
  - mobile/lib/core/theme/app_theme.dart (already expanded)
  - mobile/lib/features/member/staff_availability_screen.dart
- mobile/lib/features/member/member_nutrition_screen.dart
  - mobile/lib/core/theme/app_theme.dart (already expanded)
- mobile/lib/features/member/member_strength_league_screen.dart
  - mobile/lib/core/theme/app_theme.dart (already expanded)
- mobile/lib/features/member/pt_messaging_screen.dart
  - mobile/lib/core/theme/app_theme.dart (already expanded)
  - mobile/lib/features/member/chat_order.dart
- mobile/lib/features/member/health_activity_service.dart
- mobile/lib/features/member/membership_summary_card.dart
  - mobile/lib/core/theme/app_theme.dart (already expanded)
  - mobile/lib/features/member/membership_countdown.dart
- mobile/lib/core/widgets/premium_widgets.dart
  - mobile/lib/core/theme/app_theme.dart (already expanded)

## Member exercise log
Entry: mobile/lib/features/member/member_exercise_log_screen.dart
Context: Member home, exercise log
Dependencies:
- mobile/lib/core/theme/app_theme.dart
- mobile/lib/core/widgets/premium_widgets.dart
  - mobile/lib/core/theme/app_theme.dart (already expanded)
- mobile/lib/core/widgets/settled_dialog.dart
- mobile/lib/features/member/workout_history_data.dart

## PT/dietitian dashboard
Entry: mobile/lib/features/staff/staff_dashboard_screen.dart
Context: App role gate, staff workspace
Dependencies:
- mobile/lib/core/theme/app_theme.dart (already expanded)
- mobile/lib/core/widgets/premium_widgets.dart (already expanded)
- mobile/lib/core/widgets/role_navigation_bar.dart
- mobile/lib/features/staff/pt_program_editor_screen.dart
  - mobile/lib/features/staff/weekly_service_plan_screen.dart
- mobile/lib/features/staff/weekly_service_plan_screen.dart (already expanded)
- mobile/lib/features/staff/pt_appointments_screen.dart
- mobile/lib/features/staff/dietitian_plan_editor_screen.dart
- mobile/lib/features/staff/dietitian_plan_history_screen.dart
- mobile/lib/features/staff/pt_member_progress_screen.dart
- mobile/lib/features/staff/staff_availability_manage_screen.dart
  - mobile/lib/core/widgets/settled_dialog.dart
- mobile/lib/features/member/member_notifications_screen.dart
- mobile/lib/features/member/pt_messaging_screen.dart
  - mobile/lib/core/theme/app_theme.dart (already expanded)
  - mobile/lib/features/member/chat_order.dart
- mobile/lib/features/community/community_hub_screen.dart
  - mobile/lib/core/widgets/settled_dialog.dart (already expanded)

## PT program editor
Entry: mobile/lib/features/staff/pt_program_editor_screen.dart
Context: Staff/owner push route
Dependencies:
- mobile/lib/features/staff/weekly_service_plan_screen.dart

## Owner dashboard
Entry: mobile/lib/features/owner/owner_dashboard_screen.dart
Context: App role gate, owner workspace
Dependencies:
- mobile/lib/core/widgets/settled_dialog.dart
- mobile/lib/core/theme/app_theme.dart (already expanded)
- mobile/lib/core/widgets/premium_widgets.dart (already expanded)
- mobile/lib/core/widgets/role_navigation_bar.dart
- mobile/lib/features/owner/owner_membership_screen.dart
  - mobile/lib/core/widgets/settled_dialog.dart (already expanded)
- mobile/lib/features/staff/weekly_service_plan_screen.dart
- mobile/lib/features/staff/pt_program_editor_screen.dart
  - mobile/lib/features/staff/weekly_service_plan_screen.dart (already expanded)
- mobile/lib/features/owner/owner_staff_management_screen.dart
- mobile/lib/features/owner/owner_operations_screen.dart
  - mobile/lib/core/widgets/settled_dialog.dart (already expanded)
  - mobile/lib/core/theme/app_theme.dart (already expanded)
  - mobile/lib/features/owner/owner_membership_screen.dart (already expanded)
  - mobile/lib/features/owner/owner_insights_screen.dart
  - mobile/lib/features/owner/owner_staff_management_screen.dart (already expanded)
  - mobile/lib/features/owner/owner_gym_settings_screen.dart
  - mobile/lib/features/staff/group_attendance_screen.dart
  - mobile/lib/features/owner/group_classes_screen.dart
    - mobile/lib/core/widgets/settled_dialog.dart (already expanded)
  - mobile/lib/features/owner/owner_staff_shifts_screen.dart
    - mobile/lib/core/widgets/settled_dialog.dart (already expanded)
  - mobile/lib/features/owner/operations_reports_screen.dart
    - mobile/lib/core/theme/app_theme.dart (already expanded)
- mobile/lib/features/member/member_notifications_screen.dart
- mobile/lib/features/owner/owner_ai_assistant_screen.dart
  - mobile/lib/core/theme/app_theme.dart (already expanded)
- mobile/lib/features/community/community_hub_screen.dart
  - mobile/lib/core/widgets/settled_dialog.dart (already expanded)

## Reception dashboard
Entry: mobile/lib/features/reception/reception_dashboard_screen.dart
Context: App role gate, reception workspace
Dependencies:
- mobile/lib/core/theme/app_theme.dart (already expanded)
- mobile/lib/core/widgets/role_navigation_bar.dart
- mobile/lib/features/staff/group_attendance_screen.dart
- mobile/lib/features/owner/operations_reports_screen.dart
  - mobile/lib/core/theme/app_theme.dart (already expanded)

## PT chat
Entry: mobile/lib/features/member/pt_messaging_screen.dart
Context: Staff/member, push route
Dependencies:
- mobile/lib/core/theme/app_theme.dart
- mobile/lib/features/member/chat_order.dart
