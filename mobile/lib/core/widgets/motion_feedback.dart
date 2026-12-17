import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Lightweight, dependency-free entrance motion for cards and sections.
class AnimatedEntrance extends StatefulWidget {
  const AnimatedEntrance({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 520),
    this.offset = const Offset(0, .075),
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final Offset offset;

  @override
  State<AnimatedEntrance> createState() => _AnimatedEntranceState();
}

class _AnimatedEntranceState extends State<AnimatedEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      _delayTimer = Timer(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: widget.offset, end: Offset.zero).animate(curved),
        child: widget.child,
      ),
    );
  }
}

/// A short, celebratory overlay for confirmed successful actions only.
class SuccessCelebration {
  SuccessCelebration._();

  static void show(
    BuildContext context, {
    String title = 'Harika!',
    String message = 'İşlem başarıyla tamamlandı.',
  }) {
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _CelebrationLayer(
        title: title,
        message: message,
      ),
    );
    overlay.insert(entry);
    Timer(const Duration(milliseconds: 1900), () {
      if (entry.mounted) entry.remove();
    });
  }
}

class _CelebrationLayer extends StatefulWidget {
  const _CelebrationLayer({required this.title, required this.message});
  final String title;
  final String message;

  @override
  State<_CelebrationLayer> createState() => _CelebrationLayerState();
}

class _CelebrationLayerState extends State<_CelebrationLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1650),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: IgnorePointer(
      child: Material(
        color: Colors.black.withValues(alpha: .24),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (_, __) => CustomPaint(
                  painter: _ConfettiPainter(_controller.value),
                ),
              ),
            ),
            ScaleTransition(
              scale: CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
              child: FadeTransition(
                opacity: CurvedAnimation(
                  parent: _controller,
                  curve: const Interval(0, .55, curve: Curves.easeOut),
                ),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 34),
                  padding: const EdgeInsets.fromLTRB(26, 24, 26, 22),
                  decoration: BoxDecoration(
                    color: const Color(0xFF171A1C),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: const Color(0xFFA6FF00).withValues(alpha: .55)),
                    boxShadow: const [
                      BoxShadow(color: Color(0x55000000), blurRadius: 32, spreadRadius: 3),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.check_circle_rounded, color: Color(0xFFA6FF00), size: 58),
                      const SizedBox(height: 12),
                      Text(widget.title, textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 6),
                      Text(widget.message, textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white70, height: 1.35)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter(this.progress);
  final double progress;

  static const _colors = [
    Color(0xFFA6FF00),
    Color(0xFFFF8A00),
    Color(0xFFFFFFFF),
    Color(0xFF8DD7FF),
    Color(0xFFC5A3FF),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < 42; i++) {
      final seed = i * 2.399;
      final startX = (i * 37.0 % 100) / 100 * size.width;
      final drift = math.sin(seed) * 58 * progress;
      final fall = (progress * (size.height * .72 + (i % 6) * 24));
      final x = startX + drift;
      final y = -24 + fall + (i % 7) * 13;
      final opacity = (1 - progress * .8).clamp(0.0, 1.0);
      paint.color = _colors[i % _colors.length].withValues(alpha: opacity);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(seed + progress * 7);
      final width = 5.0 + (i % 3) * 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: width, height: width * 1.8),
          const Radius.circular(2),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
