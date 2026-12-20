import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class StartupSplash extends StatelessWidget {
  const StartupSplash({super.key, this.message, this.onRetry});

  static const animationDuration = Duration(milliseconds: 1450);
  static const minimumDuration = Duration(milliseconds: 1900);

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
                  'assets/branding/startup_wordmark.svg',
                  width: 164,
                  height: 86,
                  semanticsLabel: 'H2HFİTNESS',
                ),
                const SizedBox(height: 13),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
                  duration: reduceMotion ? Duration.zero : animationDuration,
                  curve: Curves.easeOutCubic,
                  builder: (context, progress, child) => SizedBox(
                    width: 156,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ClipRect(
                        child: Align(
                          key: const ValueKey('startup-line'),
                          alignment: Alignment.centerLeft,
                          widthFactor: progress,
                          child: child,
                        ),
                      ),
                    ),
                  ),
                  child: const DecoratedBox(
                    decoration: BoxDecoration(color: Color(0xFFFF7518)),
                    child: SizedBox(width: 156, height: 3),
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
                      onPressed: onRetry, child: const Text('Tekrar dene')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
