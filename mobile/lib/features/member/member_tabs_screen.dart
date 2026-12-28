import 'announcement_prompt.dart';
import 'pt_messaging_screen.dart';
import '../../core/widgets/glass_bottom_bar.dart';
import '../../core/widgets/startup_destination.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'member_dashboard_provider.dart';
import 'member_home_screen.dart';
import 'member_workout_screen.dart';
import 'member_nutrition_screen.dart';
import 'member_calendar_screen.dart';
import 'member_profile_screen.dart';

class MemberTabsScreen extends ConsumerStatefulWidget {
  const MemberTabsScreen({super.key});
  @override
  ConsumerState<MemberTabsScreen> createState() => _MemberTabsScreenState();
}

class _MemberTabsScreenState extends ConsumerState<MemberTabsScreen> {
  String _selected = 'Ana';

  @override
  Widget build(BuildContext context) {
    final dashboard = ref.watch(memberDashboardProvider);
    if (dashboard.isLoading && !dashboard.hasValue && !dashboard.hasError) {
      return const StartupDestination.loading();
    }
    final hasPt = ref.watch(memberPtAccessProvider).asData?.value == true;
    final sections = [
      (label: 'Ana', icon: Icons.home_outlined, page: const MemberHomeScreen()),
      (
        label: 'Antrenman',
        icon: Icons.fitness_center,
        page: MemberWorkoutScreen(
          onRequestProgram:
              hasPt ? () => setState(() => _selected = 'Mesajlar') : null,
        )
      ),
      if (hasPt)
        (
          label: 'Beslenme',
          icon: Icons.restaurant,
          page: const MemberNutritionScreen()
        ),
      if (hasPt)
        (
          label: 'Mesajlar',
          icon: Icons.chat_bubble_outline,
          page: const PtMessagingScreen()
        ),
      (
        label: 'Takvim',
        icon: Icons.calendar_month_outlined,
        page: const MemberCalendarScreen()
      ),
      (
        label: 'Profil',
        icon: Icons.person_outline,
        page: const MemberProfileScreen()
      ),
    ];
    final selectedIndex =
        sections.indexWhere((section) => section.label == _selected);
    return StartupDestination(
        child: Scaffold(
      extendBody: true,
      body: SafeArea(
          top: false,
          child: Stack(children: [
            IndexedStack(
              index: selectedIndex < 0 ? 0 : selectedIndex,
              children: [
                for (final section in sections)
                  KeyedSubtree(
                      key: ValueKey(section.label), child: section.page),
              ],
            ),
            const AnnouncementPrompt(),
          ])),
      bottomNavigationBar: GlassBottomBar(
        topIndicator: true,
        tabs: [
          for (final section in sections)
            (label: section.label, icon: section.icon)
        ],
        selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
        onSelected: (index) =>
            setState(() => _selected = sections[index].label),
      ),
    ));
  }
}
