import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Local, offline artwork. Text stays separate and scales with accessibility settings.
class GymEditorialBanner extends StatelessWidget {
  const GymEditorialBanner({super.key, required this.title, this.subtitle, this.catalogue = false, this.onTap, this.imageAsset, this.tall = false});
  final String title;
  final String? subtitle;
  final bool catalogue;
  final String? imageAsset;
  final bool tall;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final width = constraints.hasBoundedWidth ? constraints.maxWidth : 360.0;
    final minHeight = (width * (tall ? .62 : .48)).clamp(132.0, tall ? 236.0 : 204.0).toDouble();
    final content = Container(
      constraints: BoxConstraints(minHeight: minHeight),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      alignment: Alignment.bottomLeft,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min, children: [
          Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: AppTheme.onAccent, fontWeight: FontWeight.w800, height: 1.12)),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(subtitle!, style: const TextStyle(color: AppTheme.onAccent, height: 1.35, fontSize: 13)),
          ],
        ])),
        if (onTap != null) ...[
          const SizedBox(width: 10),
          const CircleAvatar(radius: 20, backgroundColor: AppTheme.onAccent,
            child: Icon(Icons.arrow_outward_rounded, color: AppTheme.accent, size: 19)),
        ],
      ]),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(children: [
        Positioned.fill(child: Image.asset(
          imageAsset ?? (catalogue ? 'assets/branding/catalogue_v2.webp' : 'assets/branding/gym_editorial_v2.webp'),
          fit: BoxFit.cover, alignment: imageAsset == null ? Alignment.center : const Alignment(0, .22),
          errorBuilder: (_, __, ___) => const ColoredBox(color: AppTheme.panelRaised),
          excludeFromSemantics: true,
        )),
        const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Color(0x14530506), Color(0x48530506), Color(0xF52C1512)],
            stops: [0, .3, 1]),
        ))),
        Material(color: Colors.transparent, child: onTap == null
          ? content : InkWell(onTap: onTap, child: content)),
      ]),
    );
  });
}

class PremiumSectionTitle extends StatelessWidget {
  const PremiumSectionTitle(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 8),
    child: Row(children: [
      Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
      if (trailing != null) trailing!,
    ]),
  );
}

/// Flexible text instead of fixed-height cards. Never hides the exercise name.
class ExerciseCatalogueTile extends StatelessWidget {
  const ExerciseCatalogueTile({super.key, required this.name, required this.group, required this.icon, required this.onOpen, this.onAdd, this.description});
  final String name, group;
  final IconData icon;
  final String? description;
  final VoidCallback onOpen;
  final VoidCallback? onAdd;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: InkWell(
      onTap: onOpen, borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 13, 8, 13),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Container(width: 48, height: 48,
            decoration: BoxDecoration(color: AppTheme.panelRaised, borderRadius: BorderRadius.circular(AppTheme.radiusControl), border: Border.all(color: AppTheme.surfaceBorder)),
            child: Icon(icon, color: AppTheme.accent, size: 23)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: Theme.of(context).textTheme.titleMedium),
            if (group.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text(group, style: Theme.of(context).textTheme.bodySmall)),
            if (description?.trim().isNotEmpty == true) Padding(padding: const EdgeInsets.only(top: 4), child: Text(description!, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall)),
          ])),
          if (onAdd != null) IconButton(onPressed: onAdd, tooltip: 'Antrenmana ekle', icon: const Icon(Icons.add_circle_outline, color: AppTheme.orange))
          else const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.chevron_right, color: AppTheme.muted)),
        ]),
      ),
    ),
  );
}

IconData exerciseCategoryIcon(String category) {
  final value = category.toLowerCase();
  if (value.contains('kardiyo')) return Icons.directions_run_rounded;
  if (value.contains('bacak') || value.contains('kalça') || value.contains('baldır')) return Icons.directions_walk_rounded;
  if (value.contains('karın') || value.contains('gövde')) return Icons.self_improvement_rounded;
  if (value.contains('sırt') || value.contains('omuz')) return Icons.accessibility_new_rounded;
  return Icons.fitness_center_rounded;
}


class PremiumQuickAction extends StatelessWidget {
  const PremiumQuickAction({super.key, required this.icon, required this.title,
    required this.subtitle, required this.onTap});
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: AppTheme.orange, size: 22),
          const SizedBox(height: 9),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
    ),
  );
}
