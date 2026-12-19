import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Colored arcs identify available readings, not exercise targets.
class HealthActivityRing extends StatelessWidget {
  const HealthActivityRing({
    super.key,
    required this.steps,
    this.distanceMeters,
    this.restingHeartRate,
    this.measuredAt,
    this.refreshing = false,
  });

  final int? steps;
  final double? distanceMeters;
  final double? restingHeartRate;
  final DateTime? measuredAt;
  final bool refreshing;

  static const _colors = [
    Color(0xFFFFA36D), Color(0xFF66D9D5), Color(0xFFB4A2FF),
  ];

  @override
  Widget build(BuildContext context) {
    final valid = steps != null && steps! >= 0;
    final distance = distanceMeters;
    final pulse = restingHeartRate;
    final time = measuredAt?.toLocal();
    final timeLabel = time == null ? null
        : MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(time));
    final value = valid ? steps.toString() : '—';
    final values = [
      value,
      distance == null ? '—' : '${(distance / 1000).toStringAsFixed(2)} km',
      pulse == null ? '—' : '${pulse.round()} atım/dk',
    ];
    return Column(children: [
      const SizedBox(height: 16),
      LayoutBuilder(builder: (context, constraints) {
        final diameter = constraints.maxWidth.clamp(0.0, 240.0).toDouble();
        return Semantics(
          label: valid ? 'Bugünkü adımlar: $value' : 'Adım verisi bulunamadı',
          child: ExcludeSemantics(
            child: SizedBox.square(
              dimension: diameter,
              child: CustomPaint(
                painter: _HealthArcs(_colors, [valid, distance != null, pulse != null]),
                child: Padding(
                  padding: EdgeInsets.all(diameter * 0.30),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.directions_walk_rounded, color: _colors[0], size: 24),
                      Text(value, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
                      const Text('Bugün', style: TextStyle(color: AppTheme.muted)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
      const SizedBox(height: 12),
      for (var i = 0; i < values.length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Container(width: 10, height: 10,
                decoration: BoxDecoration(color: _colors[i], shape: BoxShape.circle)),
            const SizedBox(width: 10),
            Expanded(child: Text(const ['Bugünkü adımlar', 'Son mesafe kaydı', 'Dinlenik nabız'][i])),
            const SizedBox(width: 8),
            Flexible(child: Text(values[i], textAlign: TextAlign.end,
                style: const TextStyle(fontWeight: FontWeight.w700))),
          ]),
        ),
      const SizedBox(height: 8),
      Text(refreshing ? 'Veriler yenileniyor…'
          : !valid ? 'Adım verisi şu anda yok'
          : timeLabel == null ? 'Cihazından okunan veri' : 'Son okuma: $timeLabel',
          textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.muted)),
      const SizedBox(height: 10),
    ]);
  }
}

class _HealthArcs extends CustomPainter {
  const _HealthArcs(this.colors, this.available);
  final List<Color> colors;
  final List<bool> available;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final stroke = size.shortestSide * 0.052;
    if (stroke <= 0) return;
    for (var i = 0; i < colors.length; i++) {
      final radius = size.shortestSide * (0.45 - i * 0.085);
      final paint = Paint()..style = PaintingStyle.stroke
        ..strokeWidth = stroke..strokeCap = StrokeCap.round;
      canvas.drawCircle(center, radius, paint..color = AppTheme.surfaceBorder);
      if (available[i]) {
        // Fixed, staggered gaps identify the three metrics. Arc length is not
        // scaled by a target, calorie budget, or exercise amount.
        canvas.drawArc(Rect.fromCircle(center: center, radius: radius),
          -math.pi / 2 + i * 0.52, math.pi * 1.72, false,
          paint..color = colors[i]);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HealthArcs oldDelegate) =>
      oldDelegate.available.toString() != available.toString();
}
