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
  late final _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed) _finishIntro();
    });

  bool _introComplete = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.animate || MediaQuery.disableAnimationsOf(context)) {
      _intro.value = 1;
    } else {
      _intro.forward();
    }
  }

  void _finishIntro() {
    if (_introComplete) return;
    _introComplete = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onIntroComplete?.call();
    });
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemNavigationBarColor: AppTheme.accent,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        child: Scaffold(
          backgroundColor: AppTheme.accent,
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: AnimatedBuilder(
                  animation: _intro,
                  builder: (context, _) {
                    final time = _intro.value;
                    final name =
                        const Interval(.08, .54, curve: Curves.easeOutCubic)
                            .transform(time);
                    final rule =
                        const Interval(.32, .81, curve: Curves.easeInOutCubic)
                            .transform(time);
                    final motto =
                        const Interval(.62, .98, curve: Curves.easeOutCubic)
                            .transform(time);

                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Opacity(
                          opacity: name,
                          child: Transform.translate(
                            offset: Offset(0, 8 * (1 - name)),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'H2H FITNESS',
                                style: TextStyle(
                                  color: AppTheme.onAccent,
                                  fontFamily: 'BarlowCondensed',
                                  fontSize: 54,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Transform.scale(
                          scaleX: rule,
                          child: Container(
                            width: 96,
                            height: 3,
                            decoration: BoxDecoration(
                              color: AppTheme.onAccent,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Opacity(
                          opacity: motto,
                          child: const Text(
                            'En iyisinin bir iyisi',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppTheme.onAccent,
                              fontFamily: 'Outfit',
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (widget.message case final message?) ...[
                          const SizedBox(height: 24),
                          Text(
                            message,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppTheme.onAccent),
                          ),
                        ],
                        if (widget.onRetry case final retry?)
                          TextButton(
                            onPressed: retry,
                            style: TextButton.styleFrom(
                                foregroundColor: AppTheme.onAccent),
                            child: const Text('Tekrar dene'),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
}
