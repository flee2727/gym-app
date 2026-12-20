import 'announcement_prompt.dart';
import 'package:flutter/material.dart';
import 'member_home_screen.dart';
import 'member_workout_screen.dart';
import 'member_nutrition_screen.dart';
import 'member_calendar_screen.dart';
import 'member_profile_screen.dart';

class MemberTabsScreen extends StatefulWidget {
  const MemberTabsScreen({super.key});
  @override
  State<MemberTabsScreen> createState() => _MemberTabsScreenState();
}
class _MemberTabsScreenState extends State<MemberTabsScreen> {
  int _index = 0;
  static const _pages = [
    MemberHomeScreen(),
    MemberWorkoutScreen(),
    MemberNutritionScreen(),
    MemberCalendarScreen(),
    MemberProfileScreen(),
  ];
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(children: [
      IndexedStack(index: _index, children: _pages),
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
            selectedIndex: _index,
            onDestinationSelected: (value) => setState(() => _index = value),
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Ana'),
              NavigationDestination(icon: Icon(Icons.fitness_center_outlined), selectedIcon: Icon(Icons.fitness_center), label: 'Antrenman'),
              NavigationDestination(icon: Icon(Icons.restaurant_outlined), selectedIcon: Icon(Icons.restaurant), label: 'Beslenme'),
              NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Takvim'),
              NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profil'),
            ],
          ),
        ),
      ),
    ),
  );
}
