import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class RoleNavigationBar extends StatelessWidget {
  const RoleNavigationBar({
    super.key,
    required this.currentIndex,
    required this.destinations,
    required this.onSelected,
  });

  final int currentIndex;
  final List<NavigationDestination> destinations;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppTheme.surfaceBorder))),
    child: NavigationBar(
    height: 64,
    labelBehavior: destinations.length >= 5 && MediaQuery.sizeOf(context).width < 430
      ? NavigationDestinationLabelBehavior.onlyShowSelected
      : NavigationDestinationLabelBehavior.alwaysShow,
    selectedIndex: currentIndex,
    onDestinationSelected: onSelected,
    destinations: destinations,
    ),
  );
}
