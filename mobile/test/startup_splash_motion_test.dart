import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/theme/app_theme.dart';
import 'package:gym_app/core/widgets/startup_splash.dart';

void main() {
  testWidgets('shine crosses H2H once while the loading animation continues',
      (tester) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: StartupSplash()));
    expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        AppTheme.canvas);
    expect(find.byType(ShaderMask), findsNWidgets(2));

    await tester.pump(const Duration(milliseconds: 1300));
    expect(find.byType(ShaderMask), findsNWidgets(3));
    expect(find.text('en iyisinin bir iyisi'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(ShaderMask), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('reduced motion displays the finished wordmark without a ticker',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
            disableAnimations: true, textScaler: const TextScaler.linear(1.5)),
        child: child!,
      ),
      home: const StartupSplash(),
    ));
    await tester.pumpAndSettle();
    expect(find.text('FITNESS'), findsOneWidget);
    expect(find.text('en iyisinin bir iyisi'), findsOneWidget);
    expect(find.byType(ShaderMask), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
