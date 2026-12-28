import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_motion.dart';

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
    if (tabs.isEmpty) return const SizedBox.shrink();
    final radius = BorderRadius.circular(24);
    final alignment = tabs.length == 1
        ? 0.0
        : 2.0 * selectedIndex.clamp(0, tabs.length - 1) / (tabs.length - 1) - 1;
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
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: IgnorePointer(
                          child: AnimatedAlign(
                            duration: motionDuration(context, 270),
                            curve: Curves.easeOutCubic,
                            alignment: Alignment(
                              alignment,
                              topIndicator ? -1 : 0,
                            ),
                            child: FractionallySizedBox(
                              widthFactor: 1 / tabs.length,
                              heightFactor: topIndicator ? null : 1,
                              child: topIndicator
                                  ? Center(
                                      heightFactor: 1,
                                      child: Container(
                                        margin: const EdgeInsets.only(top: 6),
                                        width: 26,
                                        height: 2,
                                        decoration: BoxDecoration(
                                          color: AppTheme.accent,
                                          borderRadius:
                                              BorderRadius.circular(2),
                                        ),
                                      ),
                                    )
                                  : DecoratedBox(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(16),
                                        color: AppTheme.accent
                                            .withValues(alpha: .10),
                                        border: Border.all(
                                          color: AppTheme.accent
                                              .withValues(alpha: .25),
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ),
                      Row(children: [
                        for (var index = 0; index < tabs.length; index++)
                          Expanded(child: _tab(context, index)),
                      ]),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, int index) {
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
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (topIndicator) const SizedBox(height: 7),
            AnimatedScale(
              scale: selected ? 1.06 : 1,
              duration: motionDuration(context, 210),
              curve: Curves.easeOut,
              child: Icon(tab.icon, color: tone, size: 21),
            ),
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
