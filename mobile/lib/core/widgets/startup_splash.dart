import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class StartupSplash extends StatelessWidget {
  const StartupSplash({super.key, this.message, this.onRetry});

  static const animationDuration = Duration(milliseconds: 1550);
  static const minimumDuration = Duration(milliseconds: 1900);

  static const _accent = Color(0xFFFF7518);
  static const _lineInterval = Interval(.10, .68, curve: Curves.easeOutCubic);
  static const _sloganInterval = Interval(.68, 1, curve: Curves.easeOutCubic);

  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: const Color(0xFF090909),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SvgPicture.asset(
                  'assets/branding/gym_logo.svg',
                  width: 112,
                  height: 112,
                ),
                const SizedBox(height: 14),
                const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'H2H FITNESS',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
                  duration: reduceMotion ? Duration.zero : animationDuration,
                  builder: (context, progress, slogan) {
                    final line = _lineInterval.transform(progress);
                    final reveal = _sloganInterval.transform(progress);
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: 3,
                          child: Opacity(
                            key: const ValueKey('startup-line'),
                            opacity: line,
                            child: Transform.translate(
                              offset: Offset(0, 12 * (1 - line)),
                              child: Container(
                                width: 136 * line,
                                decoration: BoxDecoration(
                                  color: _accent,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Opacity(
                          key: const ValueKey('startup-slogan'),
                          opacity: reveal,
                          child: Transform.translate(
                            offset: Offset(0, 8 * (1 - reveal)),
                            child: slogan,
                          ),
                        ),
                      ],
                    );
                  },
                  child: const Text(
                    '“En iyisi’nin birisi”',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      letterSpacing: .8,
                    ),
                  ),
                ),
                if (message != null) ...[
                  const SizedBox(height: 24),
                  Text(
                    message!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFFB0B0B0)),
                  ),
                ],
                if (onRetry != null)
                  TextButton(
                    onPressed: onRetry,
                    child: const Text('Tekrar dene'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
