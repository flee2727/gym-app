import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class GlassBottomBar extends StatelessWidget {
  const GlassBottomBar({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<({String label, IconData icon})> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(24);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(10, 4, 10, 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: const [
            BoxShadow(
                color: Color(0x66000000), blurRadius: 22, offset: Offset(0, 7)),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: const Color(0x335F789C)),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xE6293848),
                    Color(0xDE122034),
                    Color(0xEB101A27)
                  ],
                ),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Row(children: [
                    for (var index = 0; index < tabs.length; index++)
                      Expanded(child: _tab(index)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(int index) {
    final tab = tabs[index];
    final selected = index == selectedIndex;
    final tone = selected ? AppTheme.lime : AppTheme.muted;
    final radius = BorderRadius.circular(16);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: radius,
        onTap: () => onSelected(index),
        child: Container(
          constraints: const BoxConstraints(minHeight: 50),
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          decoration: selected
              ? BoxDecoration(
                  borderRadius: radius,
                  color: AppTheme.lime.withValues(alpha: .10),
                  border:
                      Border.all(color: AppTheme.lime.withValues(alpha: .25)),
                )
              : null,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(tab.icon, color: tone, size: 21),
            const SizedBox(height: 3),
            Text(tab.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: tone,
                    fontSize: 10,
                    height: 1.05,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600)),
          ]),
        ),
      ),
    );
  }
}
