import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_motion.dart';

/// Non-blocking feedback for a confirmed, successful operation.
void showSuccessFeedback(BuildContext context, String message,
    {bool celebrate = false}) {
  final color = Theme.of(context).colorScheme.onSurface;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      showCloseIcon: true,
      closeIconColor: color,
      content: Row(
        children: [
          _SuccessMark(color: color, celebrate: celebrate),
          const SizedBox(width: 12),
          Expanded(child: Text(message)),
        ],
      ),
    ),
    snackBarAnimationStyle: AnimationStyle(
      duration: motionDuration(context, 240),
      reverseDuration: motionDuration(context, 160),
    ),
  );
}

class _SuccessMark extends StatelessWidget {
  const _SuccessMark({required this.color, required this.celebrate});

  final Color color;
  final bool celebrate;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(Icons.check_circle_outline_rounded, color: color);
    if (MediaQuery.disableAnimationsOf(context)) return icon;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 460),
      child: icon,
      builder: (_, time, child) => CustomPaint(
        painter: celebrate ? _Confetti(time) : null,
        child: Transform.scale(
          scale: .72 + .28 * Curves.easeOutBack.transform(time),
          child: child,
        ),
      ),
    );
  }
}

class _Confetti extends CustomPainter {
  const _Confetti(this.time);

  final double time;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final distance = 8 + 15 * Curves.easeOut.transform(time);
    final paint = Paint();
    const colors = [AppTheme.accent, AppTheme.sageInk, AppTheme.blue];
    for (var index = 0; index < 9; index++) {
      final angle = index * math.pi * 2 / 9;
      final offset = Offset(math.cos(angle), math.sin(angle)) * distance;
      paint.color = colors[index % colors.length].withValues(alpha: 1 - time);
      canvas.drawCircle(center + offset, 1.8, paint);
    }
  }

  @override
  bool shouldRepaint(_Confetti oldDelegate) => time != oldDelegate.time;
}
