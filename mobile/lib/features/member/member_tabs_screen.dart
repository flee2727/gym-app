import 'package:flutter/material.dart';
import 'member_home_screen.dart';
import 'member_workout_screen.dart';
import 'member_sport_features_screen.dart';
import '../../core/widgets/role_navigation_bar.dart';
import 'member_profile_screen.dart';
import 'member_pricing_screen.dart';

class MemberTabsScreen extends StatefulWidget {
  const MemberTabsScreen({super.key});
  @override
  State<MemberTabsScreen> createState() => _MemberTabsScreenState();
}
class _MemberTabsScreenState extends State<MemberTabsScreen> {
  int _index = 0;
  final _visited = <int>{0};
  static const _pages = [
    MemberHomeScreen(),
    MemberWorkoutScreen(),
    MemberGrowthHubScreen(),
    MemberProfileScreen(),
    MemberPricingScreen(),
  ];
  @override
  Widget build(BuildContext context) => Scaffold(
    body: IndexedStack(index: _index, children: List.generate(_pages.length, (i) => _visited.contains(i) ? _pages[i] : const SizedBox.shrink())),
    bottomNavigationBar: RoleNavigationBar(
      currentIndex: _index,
      onSelected: (value) => setState(() { _index = value; _visited.add(value); }),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Ana Sayfa'),
        NavigationDestination(icon: Icon(Icons.fitness_center_outlined), selectedIcon: Icon(Icons.fitness_center), label: 'Antrenman'),
        NavigationDestination(icon: Icon(Icons.insights), selectedIcon: Icon(Icons.insights), label: 'Gelişim'),
        NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profil'),
        NavigationDestination(icon: Icon(Icons.sell_outlined), selectedIcon: Icon(Icons.sell), label: 'Paketler'),
      ],
    ),
  );
}
