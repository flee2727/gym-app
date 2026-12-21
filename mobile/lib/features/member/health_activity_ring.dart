import 'dart:math' as math;
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Colored arcs identify available readings, not exercise targets.
class HealthActivityRing extends StatelessWidget {
  const HealthActivityRing({
    super.key,
    required this.steps,
    this.distanceMeters,
    this.restingHeartRate,
    this.heartRate,
    this.sleepMinutes,
    this.workoutAt,
    this.measuredAt,
    this.refreshing = false,
  });

  final int? steps;
  final double? distanceMeters;
  final double? restingHeartRate;
  final double? heartRate;
  final int? sleepMinutes;
  final DateTime? workoutAt;
  final DateTime? measuredAt;
  final bool refreshing;

  static const _colors = [
    Color(0xFFFF345D), Color(0xFF00D8F2), Color(0xFFCCFA00),
    Color(0xFFFFA36C), Color(0xFFB2A0FF), Color(0xFF76DCAF),
  ];

  static const _labels = ['Bugünkü adımlar', 'Son mesafe kaydı', 'Dinlenik nabız', 'Son nabız', 'Son uyku kaydı', 'Son antrenman kaydı'];
  static const _numberStyle = TextStyle(
    fontWeight: FontWeight.w700,
    fontFeatures: [FontFeature.tabularFigures()],
    letterSpacing: -0.45,
    height: 1.12,
  );

  static String _formatSteps(int number) {
    final raw = number.toString();
    final out = StringBuffer();
    for (var i = 0; i < raw.length; i++) {
      if (i > 0 && (raw.length - i) % 3 == 0) out.write('.');
      out.write(raw[i]);
    }
    return out.toString();
  }

  @override
  Widget build(BuildContext context) {
    final valid = steps != null && steps! >= 0;
    final distance = distanceMeters;
    final pulse = restingHeartRate;
    final time = measuredAt?.toLocal();
    final timeLabel = time == null ? null
        : MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(time));
    final value = valid ? _formatSteps(steps!) : '—';
    final values = [
      value,
      distance == null ? '—' : '${(distance / 1000).toStringAsFixed(2).replaceAll('.', ',')} km',
      pulse == null ? '—' : '${pulse.round()} atım/dk',
      heartRate == null ? '—' : '${heartRate!.round()} atım/dk',
      sleepMinutes == null ? '—' : '${sleepMinutes! ~/ 60} sa ${sleepMinutes! % 60} dk',
      workoutAt == null ? '—' : MaterialLocalizations.of(context)
          .formatTimeOfDay(TimeOfDay.fromDateTime(workoutAt!.toLocal())),
    ];
    final available = [valid, distance != null, pulse != null, heartRate != null, sleepMinutes != null, workoutAt != null];
    final content = Column(mainAxisSize: MainAxisSize.min, children: [
      const SizedBox(height: 16),
      LayoutBuilder(builder: (context, constraints) {
        final diameter = constraints.maxWidth.clamp(0.0, 240.0).toDouble();
        return Semantics(
          label: valid ? 'Bugünkü adımlar: $value' : 'Adım verisi bulunamadı',
          child: ExcludeSemantics(
            child: SizedBox.square(
              dimension: diameter,
              child: CustomPaint(
                painter: _HealthArcs(_colors, available),
                child: Padding(
                  padding: EdgeInsets.all(diameter * 0.35),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.directions_walk_rounded, color: _colors[0], size: 19),
                      const SizedBox(height: 3),
                      Text(value, style: _numberStyle.copyWith(fontSize: 29, color: AppTheme.white)),
                      const SizedBox(height: 2),
                      const Text('adım', style: TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w500,
                        color: AppTheme.muted, height: 1.1,
                      )),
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
          padding: const EdgeInsets.only(bottom: 6),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppTheme.panelRaised,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              child: LayoutBuilder(builder: (context, constraints) {
                final label = Row(children: [
                  Container(width: 9, height: 9,
                    decoration: BoxDecoration(color: _colors[i], shape: BoxShape.circle)),
                  const SizedBox(width: 9),
                  Expanded(child: Text(_labels[i], style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w500, height: 1.25,
                    color: AppTheme.white,
                  ))),
                ]);
                final reading = Text(values[i], textAlign: TextAlign.end,
                  style: _numberStyle.copyWith(fontSize: 17, color: _colors[i]));
                final prefersStack = constraints.maxWidth <
                  230 * MediaQuery.textScalerOf(context).scale(1);
                if (prefersStack) {
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [label, const SizedBox(height: 4), reading]);
                }
                return Row(children: [
                  Expanded(flex: 5, child: label),
                  const SizedBox(width: 8),
                  Flexible(flex: 5, child: reading),
                ]);
              }),
            ),
          ),
        ),
      const SizedBox(height: 8),
      Text(refreshing ? 'Veriler yenileniyor…'
          : !available.any((v) => v) ? 'Adım verisi şu anda yok'
          : timeLabel == null ? 'Cihazından okunan veri' : 'Son okuma: $timeLabel',
          textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.muted)),
      const SizedBox(height: 10),
    ]);
    // The normal activity page already scrolls; allow a bounded placement
    // (including compact panels and large accessibility text) to scroll too.
    return LayoutBuilder(builder: (context, constraints) {
      if (!constraints.hasBoundedHeight) return content;
      return SingleChildScrollView(child: content);
    });
  }
}

class _HealthArcs extends CustomPainter {
  const _HealthArcs(this.colors, this.available);
  final List<Color> colors;
  final List<bool> available;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final stroke = size.shortestSide * 0.035;
    if (stroke <= 0) return;
    for (var i = 0; i < colors.length; i++) {
      final radius = size.shortestSide * (0.46 - i * 0.045);
      final paint = Paint()..style = PaintingStyle.stroke
        ..strokeWidth = stroke..strokeCap = StrokeCap.round;
      canvas.drawCircle(center, radius, paint..color = AppTheme.surfaceBorder);
      if (available[i]) {
        // Fixed, staggered gaps identify the readings. Arc length is not
        // scaled by a target, calorie budget, or exercise amount.
        canvas.drawArc(Rect.fromCircle(center: center, radius: radius),
          -math.pi / 2 + i * 0.52, math.pi * 1.64, false,
          paint..color = colors[i]);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HealthArcs oldDelegate) =>
      oldDelegate.available.toString() != available.toString() ||
      oldDelegate.colors.toString() != colors.toString();
}
