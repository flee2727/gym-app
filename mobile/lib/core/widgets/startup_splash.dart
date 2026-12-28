import 'dart:math' as math;
import 'dart:ui' show FontVariation, ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

class StartupSplash extends StatefulWidget {
  const StartupSplash({
    super.key,
    this.message,
    this.onRetry,
    this.animate = true,
    this.onIntroComplete,
  });

  final String? message;
  final VoidCallback? onRetry;
  final bool animate;
  final VoidCallback? onIntroComplete;

  @override
  State<StartupSplash> createState() => _StartupSplashState();
}

class _StartupSplashState extends State<StartupSplash>
    with SingleTickerProviderStateMixin {
  static const _burgundy = AppTheme.accent;
  static const _warmBurgundy = Color(0xFF842C36);
  static const _reveal = Cubic(.16, 1, .3, 1);
  static const _shineStart = 1100;
  static const _shineDuration = 1200;
  static const _introEnd = Duration(
    milliseconds: _shineStart + _shineDuration + 300,
  );

  bool _introComplete = false;
  bool get _reduceMotion =>
      !widget.animate || MediaQuery.disableAnimationsOf(context);
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  )..addListener(_checkIntroProgress);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_reduceMotion) {
      _clock.stop();
      _finishIntro();
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  void _checkIntroProgress() {
    if ((_clock.lastElapsedDuration ?? Duration.zero) >= _introEnd) {
      _finishIntro();
    }
  }

  void _finishIntro() {
    if (_introComplete || widget.onIntroComplete == null) return;
    _introComplete = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onIntroComplete?.call();
    });
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  double _segment(double time, int start, int duration, Curve curve) =>
      curve.transform(((time - start) / duration).clamp(0.0, 1.0));

  double _wave(double time, int period) =>
      (1 - math.cos(2 * math.pi * (time % period) / period)) / 2;

  @override
  Widget build(BuildContext context) {
    final reduced = _reduceMotion;
    final splash = Scaffold(
      backgroundColor: AppTheme.canvas,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _clock,
          builder: (context, _) {
            final time =
                (_clock.lastElapsedDuration?.inMicroseconds ?? 0) / 1000;
            final reveal = reduced ? 1.0 : _segment(time, 100, 900, _reveal);
            final line = reduced ? 1.0 : _segment(time, 500, 850, _reveal);
            final motto = reduced ? 1.0 : _segment(time, 1050, 900, _reveal);
            final shine =
                _segment(time, _shineStart, _shineDuration, Curves.easeInOut);
            final pulse =
                reduced || time < 1400 ? 0.0 : _wave(time - 1400, 2400);
            final breathe = reduced ? .5 : _wave(time, 2800);
            final mottoGlow =
                reduced || time < 2000 ? 0.0 : _wave(time - 2000, 3000);
            final sweep = reduced || time < 1400
                ? null
                : Curves.easeInOut.transform(((time - 1400) % 1500) / 1500);
            return Stack(
              fit: StackFit.expand,
              alignment: Alignment.center,
              children: [
                Center(
                  child: Transform.scale(
                    scale: .92 + .23 * breathe,
                    child: Container(
                      width: 300,
                      height: 300,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            AppTheme.sage
                                .withValues(alpha: .13 + .09 * breathe),
                            Colors.transparent
                          ],
                          radius: .7,
                        ),
                      ),
                    ),
                  ),
                ),
                Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Transform.translate(
                      offset: const Offset(0, -20),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Opacity(
                          opacity: reveal,
                          child: Transform.scale(
                            scale: .93 + .07 * reveal,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: ImageFiltered(
                                enabled: reveal < 1,
                                imageFilter: ImageFilter.blur(
                                    sigmaX: 6 * (1 - reveal),
                                    sigmaY: 6 * (1 - reveal)),
                                child: _wordmark(!reduced &&
                                        time >= _shineStart &&
                                        time < _shineStart + _shineDuration
                                    ? shine
                                    : null),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        _progressLine(line, pulse, sweep),
                        if (widget.message != null) ...[
                          const SizedBox(height: 24),
                          Text(widget.message!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: AppTheme.muted)),
                        ],
                        if (widget.onRetry != null)
                          TextButton(
                              onPressed: widget.onRetry,
                              child: const Text('Tekrar dene')),
                      ]),
                    ),
                  ),
                ),
                if (widget.message == null && widget.onRetry == null)
                  Align(
                    alignment: const Alignment(0, .54),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Opacity(
                        opacity: motto,
                        child: Transform.translate(
                          offset: Offset(0, 10 * (1 - motto)),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child:
                                Row(mainAxisSize: MainAxisSize.min, children: [
                              _mottoLine(false),
                              const SizedBox(width: 12),
                              Text('en iyisinin bir iyisi',
                                  style: TextStyle(
                                    color: Color.lerp(
                                        AppTheme.ink, _burgundy, mottoGlow),
                                    fontFamily: 'Outfit',
                                    fontVariations: const [
                                      FontVariation.weight(700)
                                    ],
                                    fontSize: 16,
                                    letterSpacing: 2.2,
                                    shadows: [
                                      Shadow(
                                          color: _burgundy.withValues(
                                              alpha: .1 + .15 * mottoGlow),
                                          blurRadius: 14 + 8 * mottoGlow)
                                    ],
                                  )),
                              const SizedBox(width: 12),
                              _mottoLine(true),
                            ]),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppTheme.canvas,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: splash,
    );
  }

  Widget _wordmark(double? shine) {
    const style = TextStyle(
      fontFamily: 'BarlowCondensed',
      fontWeight: FontWeight.w800,
      fontSize: 54,
      height: .95,
      letterSpacing: 1.6,
      color: Colors.white,
    );
    final h2h = ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_warmBurgundy, _burgundy, Color(0xFF410B12)],
        stops: [0, .55, 1],
      ).createShader(bounds),
      child: const Text('H2H', style: style),
    );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Stack(children: [
        const ExcludeSemantics(
            child: Text('H2H',
                style: TextStyle(
                  fontFamily: 'BarlowCondensed',
                  fontWeight: FontWeight.w800,
                  fontSize: 54,
                  height: .95,
                  letterSpacing: 1.6,
                  color: _burgundy,
                  shadows: [Shadow(color: Color(0x25530506), blurRadius: 12)],
                ))),
        if (shine == null)
          h2h
        else
          ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (bounds) {
              final x = -1.5 + 3 * shine;
              return LinearGradient(
                begin: Alignment(x - .35, -1),
                end: Alignment(x + .35, 1),
                colors: const [
                  Colors.transparent,
                  AppTheme.onAccent,
                  Colors.transparent
                ],
              ).createShader(bounds);
            },
            child: h2h,
          ),
      ]),
      const SizedBox(width: 10),
      ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (bounds) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppTheme.ink, Color(0xFF674A3C)],
          stops: [.3, 1],
        ).createShader(bounds),
        child: const Text('FITNESS', style: style),
      ),
    ]);
  }

  Widget _progressLine(double grow, double pulse, double? sweep) =>
      Transform.scale(
        scaleX: grow,
        child: Container(
          width: 152,
          height: 4,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(
                  color: _burgundy.withValues(alpha: .22 + .25 * pulse),
                  blurRadius: 10 + 10 * pulse)
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Stack(fit: StackFit.expand, children: [
              const DecoratedBox(
                  decoration: BoxDecoration(
                      gradient: LinearGradient(
                colors: [
                  Color(0xFF683039),
                  _burgundy,
                  _warmBurgundy,
                  _burgundy,
                  Color(0xFF683039)
                ],
              ))),
              if (sweep != null)
                FractionalTranslation(
                  translation: Offset(2 * sweep - 1, 0),
                  child: const DecoratedBox(
                      decoration: BoxDecoration(
                          gradient: LinearGradient(
                    colors: [
                      Colors.transparent,
                      AppTheme.onAccent,
                      Colors.transparent
                    ],
                  ))),
                ),
            ]),
          ),
        ),
      );

  Widget _mottoLine(bool right) => Container(
        width: 28,
        height: 1.5,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          gradient: LinearGradient(
            colors: right
                ? [_burgundy.withValues(alpha: .75), Colors.transparent]
                : [Colors.transparent, _burgundy.withValues(alpha: .75)],
          ),
        ),
      );
}
