import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class GlassBottomBar extends StatelessWidget {
  const GlassBottomBar({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
    this.topIndicator = false,
  });

  final List<({String label, IconData icon})> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool topIndicator;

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
                color: Color(0x26530506), blurRadius: 22, offset: Offset(0, 7)),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: const Color(0x80969588)),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xF6F7E8D9),
                    Color(0xECE5D6C4),
                    Color(0xE3C5C1B1)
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
    final tone = selected ? AppTheme.accent : AppTheme.sageInk;
    final radius = BorderRadius.circular(16);
    final label = Text(tab.label,
        textAlign: TextAlign.center,
        maxLines: topIndicator ? 1 : 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
            color: tone,
            fontSize: 10,
            height: 1.05,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600));
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: radius,
        onTap: () => onSelected(index),
        child: Container(
          constraints: const BoxConstraints(minHeight: 50),
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          decoration: selected && !topIndicator
              ? BoxDecoration(
                  borderRadius: radius,
                  color: AppTheme.accent.withValues(alpha: .10),
                  border:
                      Border.all(color: AppTheme.accent.withValues(alpha: .25)),
                )
              : null,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (topIndicator) ...[
              Container(
                width: 27,
                height: 2,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2),
                  color: selected ? AppTheme.accent : Colors.transparent,
                  boxShadow: [
                    if (selected)
                      BoxShadow(
                        color: AppTheme.accent.withValues(alpha: .24),
                        blurRadius: 8,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 5),
            ],
            Icon(tab.icon, color: tone, size: 21),
            const SizedBox(height: 3),
            if (topIndicator)
              FittedBox(fit: BoxFit.scaleDown, child: label)
            else
              label,
          ]),
        ),
      ),
    );
  }
}
