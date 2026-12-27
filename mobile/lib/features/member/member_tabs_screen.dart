import 'announcement_prompt.dart';
import 'pt_messaging_screen.dart';
import '../../core/theme/app_theme.dart';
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
      bottomNavigationBar: Material(
        color: AppTheme.panel,
        child: SafeArea(
          top: false,
          child: Row(children: [
            for (var index = 0; index < sections.length; index++)
              Expanded(
                  child: Semantics(
                selected: index == selectedIndex,
                button: true,
                child: InkWell(
                  onTap: () =>
                      setState(() => _selected = sections[index].label),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(sections[index].icon,
                          size: 21,
                          color: index == selectedIndex
                              ? AppTheme.lime
                              : AppTheme.muted),
                      const SizedBox(height: 3),
                      Text(sections[index].label,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 9,
                              color: index == selectedIndex
                                  ? AppTheme.lime
                                  : AppTheme.muted)),
                    ]),
                  ),
                ),
              )),
          ]),
        ),
      ),
    );
  }
}
