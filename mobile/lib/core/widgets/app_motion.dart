import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

Duration motionDuration(BuildContext context, int milliseconds) =>
    MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Duration(milliseconds: milliseconds);

class MotionReveal extends StatelessWidget {
  const MotionReveal({super.key, required this.child, this.order = 0});

  final Widget child;
  final int order;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final stagger = order.clamp(0, 4) * .1;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 380),
      child: child,
      builder: (context, value, child) {
        final progress =
            Interval(stagger, 1, curve: Curves.easeOutCubic).transform(value);
        return Opacity(
          opacity: progress,
          child: Transform.translate(
            offset: Offset(0, 8 * (1 - progress)),
            child: child,
          ),
        );
      },
    );
  }
}

class MotionValue extends StatelessWidget {
  const MotionValue(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  static final _number = RegExp(r'^(%?)(\d+)([^\d]*)$');

  @override
  Widget build(BuildContext context) {
    final match = _number.firstMatch(text);
    final target = match == null ? null : int.tryParse(match[2]!);
    if (target == null || MediaQuery.disableAnimationsOf(context)) {
      return Text(text, style: style);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: target.toDouble()),
      duration: const Duration(milliseconds: 440),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => Text(
        '${match![1]}${value.round()}${match[3]}',
        semanticsLabel: text,
        style: style,
      ),
    );
  }
}

class MotionPress extends StatefulWidget {
  const MotionPress({super.key, required this.child});

  final Widget child;

  @override
  State<MotionPress> createState() => _MotionPressState();
}

class _MotionPressState extends State<MotionPress> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return Listener(
      onPointerDown: (_) => setState(() => _pressed = true),
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: _pressed ? 1 : 0),
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: widget.child,
        builder: (_, value, child) => Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, .001)
            ..rotateX(value * .043),
          transformHitTests: false,
          child: child,
        ),
      ),
    );
  }
}

class MotionError extends StatelessWidget {
  const MotionError({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled || MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 260),
      child: child,
      builder: (_, progress, child) => Transform.translate(
        offset:
            Offset(math.sin(progress * math.pi * 4) * (1 - progress) * 6, 0),
        child: child,
      ),
    );
  }
}

class MotionIcon extends StatelessWidget {
  const MotionIcon(this.icon, {super.key, this.color, this.size = 24});

  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: motionDuration(context, 180),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: animation.drive(Tween(begin: .72, end: 1)),
            child: child,
          ),
        ),
        child: Icon(icon, key: ValueKey(icon), color: color, size: size),
      );
}

class MotionSkeleton extends StatelessWidget {
  const MotionSkeleton({super.key, required this.label, this.rows = 4});

  final String label;
  final int rows;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        liveRegion: true,
        label: label,
        child: ExcludeSemantics(
          child: ListView(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              for (var index = 0; index < rows; index++)
                MotionReveal(
                  order: index,
                  child: Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(15),
                      child: Row(children: [
                        _bar(34, 34),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _bar(145, 10),
                              const SizedBox(height: 8),
                              _bar(96, 7),
                            ],
                          ),
                        ),
                      ]),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );

  Widget _bar(double width, double height) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: AppTheme.line.withValues(alpha: .38),
          borderRadius: BorderRadius.circular(8),
        ),
      );
}

class MotionPulse extends StatelessWidget {
  const MotionPulse({
    super.key,
    required this.child,
    this.color = AppTheme.accent,
  });

  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 580),
      curve: Curves.easeOut,
      child: child,
      builder: (_, time, child) => Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: Transform.scale(
                scale: 1 + .28 * time,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      width: 2,
                      color: color.withValues(alpha: .32 * (1 - time)),
                    ),
                  ),
                ),
              ),
            ),
          ),
          child!,
        ],
      ),
    );
  }
}

class MotionShine extends StatelessWidget {
  const MotionShine({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: -1.8, end: 1.8),
      duration: const Duration(milliseconds: 680),
      curve: Curves.easeInOut,
      child: child,
      builder: (_, position, child) => Stack(
        children: [
          child!,
          Positioned.fill(
            child: IgnorePointer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment(position - .35, -.4),
                      end: Alignment(position + .35, .4),
                      colors: const [
                        Colors.transparent,
                        Color(0x45FFFFFF),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
