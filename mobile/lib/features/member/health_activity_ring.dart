import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// A circular presentation of today's measured steps. The ring is a visual
/// frame, not a goal/progress gauge; the number is the actual device reading.
class HealthActivityRing extends StatelessWidget {
  const HealthActivityRing({
    super.key,
    required this.steps,
    this.measuredAt,
    this.refreshing = false,
  });

  final int? steps;
  final DateTime? measuredAt;
  final bool refreshing;

  @override
  Widget build(BuildContext context) {
    final valid = steps != null && steps! >= 0;
    final time = measuredAt?.toLocal();
    final timeLabel = time == null
        ? null
        : MaterialLocalizations.of(context).formatTimeOfDay(
            TimeOfDay.fromDateTime(time));
    final value = valid ? steps.toString() : '—';
    return Column(
      children: [
        const SizedBox(height: 16),
        LayoutBuilder(builder: (context, constraints) {
          final diameter = constraints.maxWidth.clamp(0.0, 220.0).toDouble();
          return Semantics(
            container: true,
            label: valid ? 'Bugünkü adımlar: $value' : 'Adım verisi bulunamadı',
            child: ExcludeSemantics(
              child: SizedBox.square(
                dimension: diameter,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      width: 9,
                      color: valid ? AppTheme.orange : AppTheme.surfaceBorder,
                    ),
                    gradient: const RadialGradient(
                      colors: [AppTheme.panelRaised, AppTheme.navy],
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.directions_walk_rounded,
                              color: valid ? AppTheme.orange : AppTheme.muted,
                              size: 27),
                          const SizedBox(height: 7),
                          Text(value,
                              style: const TextStyle(
                                  fontSize: 36, fontWeight: FontWeight.w800,
                                  height: 1.05)),
                          const SizedBox(height: 5),
                          const Text('Bugünkü adımlar',
                              style: TextStyle(color: AppTheme.muted)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 10),
        Text(
          refreshing
              ? 'Veriler yenileniyor…'
              : !valid
                  ? 'Adım verisi şu anda yok'
                  : timeLabel == null
                      ? 'Cihazından okunan veri'
                      : 'Son okuma: $timeLabel',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppTheme.muted),
        ),
        const SizedBox(height: 10),
      ],
    );
  }
}
