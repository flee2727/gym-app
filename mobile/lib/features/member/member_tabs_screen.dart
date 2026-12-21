import 'announcement_prompt.dart';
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
    final hasPt = ref.watch(memberPtAccessProvider).asData?.value == true;
    final sections = [
      (label: 'Ana', icon: Icons.home_outlined, page: const MemberHomeScreen()),
      (
        label: 'Antrenman',
        icon: Icons.fitness_center,
        page: const MemberWorkoutScreen()
      ),
      if (hasPt)
        (
          label: 'Beslenme',
          icon: Icons.restaurant,
          page: const MemberNutritionScreen()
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
    return Scaffold(
      body: Stack(children: [
        IndexedStack(
          index: selectedIndex < 0 ? 0 : selectedIndex,
          children: [
            for (final section in sections)
              KeyedSubtree(key: ValueKey(section.label), child: section.page),
          ],
        ),
        const AnnouncementPrompt(),
      ]),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: NavigationBar(
              height: 66,
              selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
              onDestinationSelected: (value) =>
                  setState(() => _selected = sections[value].label),
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              destinations: [
                for (final section in sections)
                  NavigationDestination(
                      icon: Icon(section.icon), label: section.label),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
