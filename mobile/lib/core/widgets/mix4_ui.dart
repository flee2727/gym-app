import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

AppBar mix4AppBar({
  required String title,
  String? eyebrow,
  required IconData icon,
  List<Widget>? actions,
}) =>
    AppBar(
      titleSpacing: 18,
      title: Mix4Brand(title: title, eyebrow: eyebrow, icon: icon),
      actions: actions,
    );

class Mix4Brand extends StatelessWidget {
  const Mix4Brand({
    super.key,
    required this.title,
    required this.icon,
    this.eyebrow,
  });

  final String title;
  final String? eyebrow;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppTheme.lime,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: AppTheme.onAccent, size: 18),
          ),
          const SizedBox(width: 10),
          Flexible(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: AppTheme.displayFont,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
              if (eyebrow != null)
                Text(
                  eyebrow!.toUpperCase(),
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.muted,
                    fontSize: 7,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.8,
                  ),
                ),
            ],
          )),
        ],
      );
}

class Mix4PageHeader extends StatelessWidget {
  const Mix4PageHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: AppTheme.lime,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: AppTheme.lime.withValues(alpha: 0.35), blurRadius: 8),
                  ],
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  eyebrow.toUpperCase(),
                  style: const TextStyle(
                    color: AppTheme.muted,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: const TextStyle(
              fontFamily: AppTheme.displayFont,
              fontSize: 30,
              height: 0.96,
              fontWeight: FontWeight.w700,
              letterSpacing: -1.2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: const TextStyle(color: AppTheme.muted, fontSize: 11.5, height: 1.5),
          ),
        ],
      );
}

class Mix4SectionTitle extends StatelessWidget {
  const Mix4SectionTitle({super.key, required this.title, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontFamily: AppTheme.displayFont,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.3,
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      );
}

class Mix4Badge extends StatelessWidget {
  const Mix4Badge({super.key, required this.label, this.color});
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tone = color ?? AppTheme.lime;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tone.withValues(alpha: 0.22)),
      ),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          color: tone,
          fontSize: 8,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

class Mix4IconBadge extends StatelessWidget {
  const Mix4IconBadge({super.key, required this.icon, this.color, this.size = 36});
  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tone = color ?? AppTheme.lime;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(size * 0.32),
        border: Border.all(color: tone.withValues(alpha: 0.20)),
      ),
      child: Icon(icon, color: tone, size: size * 0.52),
    );
  }
}

class Mix4EmptyState extends StatelessWidget {
  const Mix4EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: AppTheme.panel,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppTheme.line),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Mix4IconBadge(icon: icon, size: 44),
                const SizedBox(height: 13),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: AppTheme.displayFont,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppTheme.muted, fontSize: 11, height: 1.5),
                ),
              ],
            ),
          ),
        ),
      );
}

class Mix4StatCard extends StatelessWidget {
  const Mix4StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.accent,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final tone = accent ?? AppTheme.lime;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Mix4IconBadge(icon: icon, color: tone, size: 30),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontFamily: AppTheme.displayFont,
              fontSize: 24,
              height: 1,
              fontWeight: FontWeight.w700,
              color: tone,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(color: AppTheme.muted, fontSize: 8.5)),
        ],
      ),
    );
  }
}
