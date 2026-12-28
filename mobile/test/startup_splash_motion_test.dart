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

    var completions = 0;
    await tester.pumpWidget(MaterialApp(
      home: StartupSplash(onIntroComplete: () => completions++),
    ));
    expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        AppTheme.canvas);
    expect(find.byType(ShaderMask), findsNWidgets(2));

    await tester.pump(const Duration(milliseconds: 1300));
    expect(find.byType(ShaderMask), findsNWidgets(3));
    expect(find.text('en iyisinin bir iyisi'), findsOneWidget);

    expect(completions, 0);
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.byType(ShaderMask), findsNWidgets(2));
    expect(completions, 0);

    await tester.pump(const Duration(milliseconds: 300));
    expect(completions, 1);
    await tester.pump(const Duration(seconds: 3));
    expect(find.byType(ShaderMask), findsNWidgets(2));
    expect(completions, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('reduced motion displays the finished wordmark without a ticker',
      (tester) async {
    var completions = 0;
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
            disableAnimations: true, textScaler: const TextScaler.linear(1.5)),
        child: child!,
      ),
      home: StartupSplash(onIntroComplete: () => completions++),
    ));
    expect(completions, 1);
    await tester.pumpAndSettle();
    expect(find.text('FITNESS'), findsOneWidget);
    expect(find.text('en iyisinin bir iyisi'), findsOneWidget);
    expect(find.byType(ShaderMask), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
