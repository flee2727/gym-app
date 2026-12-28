import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

AppBar memberSectionAppBar(String title, VoidCallback refresh) => AppBar(
      title: Row(children: [
        const Icon(Icons.bolt, size: 27, color: AppTheme.lime),
        const SizedBox(width: 8),
        Expanded(
          child: Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w900)),
        ),
      ]),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: IconButton.outlined(
            tooltip: 'Yenile',
            onPressed: refresh,
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.muted),
          ),
        ),
      ],
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(height: 1, color: AppTheme.line),
      ),
    );

class MemberPanel extends StatelessWidget {
  const MemberPanel({
    super.key,
    required this.child,
    this.accent = false,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final bool accent;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            if (accent)
              BoxShadow(
                color: AppTheme.lime.withValues(alpha: .13),
                blurRadius: 16,
              ),
          ],
        ),
        child: Material(
          color: AppTheme.panel,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: accent ? AppTheme.lime : AppTheme.line),
          ),
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  accent ? const AppTheme.accentSoft : AppTheme.panelRaised,
                  AppTheme.panel,
                ],
              ),
            ),
            padding: padding,
            child: child,
          ),
        ),
      );
}

class MemberStatusPill extends StatelessWidget {
  const MemberStatusPill(
    this.label, {
    super.key,
    this.color = AppTheme.lime,
    this.filled = false,
  });

  final String label;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          color: filled ? color : color.withValues(alpha: .13),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Text(
            label,
            style: TextStyle(
              color: filled ? AppTheme.onAccent : color,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
        ),
      );
}
