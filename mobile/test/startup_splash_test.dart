import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/widgets/startup_splash.dart';

void main() {
  final wordmark = find.byType(SvgPicture);
  final line = find.byKey(const ValueKey('startup-line'));

  testWidgets('the wordmark stays still while the orange line grows',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(280, 500));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(2),
          ),
          child: child!,
        ),
        home: const StartupSplash(message: 'Bağlantı hazırlanıyor…'),
      ),
    );

    expect(tester.widget<SvgPicture>(wordmark).semanticsLabel, 'H2HFİTNESS');
    final initialPosition = tester.getRect(wordmark);
    expect(tester.getSize(line).width, 0);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.getSize(line).width, inExclusiveRange(0, 156));
    expect(tester.getRect(wordmark), initialPosition);
    await tester.pump(StartupSplash.animationDuration);
    expect(tester.getSize(line).width, 156);
    expect(tester.getRect(wordmark), initialPosition);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion shows the full line immediately', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const StartupSplash(),
      ),
    );

    expect(tester.getSize(line).width, 156);
  });
}
