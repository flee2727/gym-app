import 'package:flutter/material.dart';

class StartupSplash extends StatelessWidget {
  const StartupSplash({super.key, required this.message, this.failed = false, this.onRetry});
  final String message;
  final bool failed;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Scaffold(backgroundColor: const Color(0xFF090909), body: SafeArea(
      child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
            duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 850),
            curve: Curves.easeOutCubic,
            builder: (context, progress, child) => Opacity(
              opacity: progress, child: Transform.scale(scale: .9 + .1 * progress, child: child)),
            child: Column(children: [
              FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Text('H', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, fontSize: 52)),
                Container(padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(color: const Color(0xFFFF7518), borderRadius: BorderRadius.circular(4)),
                  child: const Text('2', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, fontSize: 52))),
                const Text('H', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, fontSize: 52)),
              ])),
              const Text('FITNESS', style: TextStyle(color: Colors.white, fontSize: 16, letterSpacing: 7)),
              const SizedBox(height: 13),
              TweenAnimationBuilder<double>(tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
                duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 850),
                builder: (context, width, _) => Container(height: 2, width: 156 * width, color: const Color(0xFFFF7518))),
              const SizedBox(height: 16),
              const Text('EN İYİSİNİN BİR İYİSİ', textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 12, letterSpacing: 2)),
            ])),
          const SizedBox(height: 32),
          if (!failed) const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFFF7518))),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFB0B0B0))),
          if (onRetry != null) TextButton(onPressed: onRetry, child: const Text('Tekrar dene')),
        ])),
      ),
    ));
  }
}
