import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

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
      backgroundColor: AppTheme.navy,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
                  duration: reduceMotion ? Duration.zero : animationDuration,
                  builder: (context, progress, child) {
                    final title =
                        const Interval(0, .65, curve: Curves.easeOutCubic)
                            .transform(progress);
                    final line =
                        const Interval(.25, 1, curve: Curves.easeInOutCubic)
                            .transform(progress);
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Opacity(
                          opacity: title,
                          child: Transform.translate(
                              offset: Offset(0, 8 * (1 - title)), child: child),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: 144,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              width: 144 * line,
                              height: 3,
                              decoration: BoxDecoration(
                                color: AppTheme.lime,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text.rich(
                      const TextSpan(children: [
                        TextSpan(
                            text: 'H2H',
                            style: TextStyle(color: AppTheme.lime)),
                        TextSpan(
                            text: ' FİTNESS',
                            style: TextStyle(color: AppTheme.ink)),
                      ]),
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                  ),
                ),
                if (message != null) ...[
                  const SizedBox(height: 24),
                  Text(message!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppTheme.muted)),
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
