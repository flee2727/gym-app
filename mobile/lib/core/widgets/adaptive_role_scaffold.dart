import 'package:flutter/material.dart';
import 'role_navigation_bar.dart';
import '../theme/app_theme.dart';

/// The same role-authorized routes are used on narrow and wide screens.
class AdaptiveRoleScaffold extends StatelessWidget {
  const AdaptiveRoleScaffold({super.key, required this.appBar, required this.body, required this.destinations, required this.onSelected, this.currentIndex = 0});
  final PreferredSizeWidget appBar;
  final Widget body;
  final List<NavigationDestination> destinations;
  final ValueChanged<int> onSelected;
  final int currentIndex;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Scaffold(
      appBar: appBar,
      bottomNavigationBar: wide ? null : RoleNavigationBar(currentIndex: currentIndex, destinations: destinations, onSelected: onSelected),
      body: wide ? Row(children: [
        NavigationRail(
          extended: true,
          backgroundColor: AppTheme.panel,
          minExtendedWidth: 218,
          selectedIndex: currentIndex,
          onDestinationSelected: onSelected,
          destinations: [for (final d in destinations) NavigationRailDestination(icon: d.icon, selectedIcon: d.selectedIcon ?? d.icon, label: Text(d.label))],
        ),
        const VerticalDivider(width: 1, color: AppTheme.surfaceBorder),
        Expanded(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1100), child: SizedBox.expand(child: body)))),
      ]) : body,
    );
  }
}
