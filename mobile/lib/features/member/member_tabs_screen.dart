import 'package:flutter/material.dart';
import 'member_home_screen.dart';

class MemberTabsScreen extends StatefulWidget {
  const MemberTabsScreen({super.key});
  @override
  State<MemberTabsScreen> createState() => _MemberTabsScreenState();
}
class _MemberTabsScreenState extends State<MemberTabsScreen> {
  int _index = 0;
  static const _pages = [
    MemberHomeScreen(),
    _ComingSoonPage(title: 'Antrenman', icon: Icons.fitness_center),
    _ComingSoonPage(title: 'Beslenme', icon: Icons.restaurant_menu),
    _ComingSoonPage(title: 'Takvim', icon: Icons.calendar_month),
    _ComingSoonPage(title: 'Profil', icon: Icons.person_outline),
  ];
  @override
  Widget build(BuildContext context) => Scaffold(
    body: IndexedStack(index: _index, children: _pages),
    bottomNavigationBar: NavigationBar(
      selectedIndex: _index,
      onDestinationSelected: (value) => setState(() => _index = value),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Ana Sayfa'),
        NavigationDestination(icon: Icon(Icons.fitness_center), label: 'Antrenman'),
        NavigationDestination(icon: Icon(Icons.restaurant_menu), label: 'Beslenme'),
        NavigationDestination(icon: Icon(Icons.calendar_month), label: 'Takvim'),
        NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profil'),
      ],
    ),
  );
}
