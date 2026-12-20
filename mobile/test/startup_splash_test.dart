import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/widgets/startup_splash.dart';

void main() {
  const line = ValueKey('startup-line');
  const slogan = ValueKey('startup-slogan');

  testWidgets('logo shows first, then the line and slogan', (tester) async {
    await tester.binding.setSurfaceSize(const Size(280, 500));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    double opacity(Key key) => tester.widget<Opacity>(find.byKey(key)).opacity;

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: const StartupSplash(message: 'Bağlantı hazırlanıyor…'),
      ),
    );

    expect(find.byType(SvgPicture), findsOneWidget);
    expect(find.text('H2H FITNESS'), findsOneWidget);
    expect(opacity(line), 0);
    expect(opacity(slogan), 0);
    await tester.pump(const Duration(milliseconds: 600));
    expect(opacity(line), greaterThan(0));
    expect(opacity(slogan), 0);
    await tester.pump(StartupSplash.animationDuration);
    expect(opacity(slogan), 1);
    expect(find.text('“En iyisi’nin birisi”'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion shows the finished splash immediately', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const StartupSplash(),
      ),
    );

    expect(tester.widget<Opacity>(find.byKey(line)).opacity, 1);
    expect(tester.widget<Opacity>(find.byKey(slogan)).opacity, 1);
  });
}
