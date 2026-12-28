import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/theme/app_theme.dart';
import 'package:gym_app/core/widgets/startup_splash.dart';
import 'package:gym_app/core/widgets/startup_destination.dart';

void main() {
  testWidgets('burgundy intro reveals the wordmark once and then holds it',
      (tester) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var completions = 0;
    await tester.pumpWidget(MaterialApp(
      home: StartupSplash(onIntroComplete: () => completions++),
    ));
    final wordmark = find.text('H2H FITNESS');
    final opacity = find.ancestor(of: wordmark, matching: find.byType(Opacity));
    expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        AppTheme.accent);
    expect(tester.widget<Text>(wordmark).style!.color, AppTheme.onAccent);
    expect(tester.widget<Opacity>(opacity).opacity, 0);

    await tester.pump(const Duration(milliseconds: 350));
    expect(tester.widget<Opacity>(opacity).opacity, greaterThan(0.0));
    expect(completions, 0);

    await tester.pump(const Duration(milliseconds: 950));
    expect(tester.widget<Opacity>(opacity).opacity, 1);
    expect(completions, 1);

    await tester.pump(const Duration(seconds: 3));
    expect(tester.widget<Opacity>(opacity).opacity, 1);
    expect(completions, 1);
    expect(tester.takeException(), isNull);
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
    expect(find.text('H2H FITNESS'), findsOneWidget);
    expect(find.text('En iyisinin bir iyisi'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('one splash survives initialization and subsequent route loading',
      (tester) async {
    final initialized = ValueNotifier(false);
    final destination = ValueNotifier(0);
    addTearDown(initialized.dispose);
    addTearDown(destination.dispose);
    final app = MaterialApp(
      home: ValueListenableBuilder<int>(
        valueListenable: destination,
        builder: (context, stage, _) => stage == 2
            ? const StartupDestination(
                child: Scaffold(body: Text('Sayfa hazır')),
              )
            : StartupDestination.loading(key: ValueKey(stage)),
      ),
    );
    await tester.pumpWidget(ValueListenableBuilder<bool>(
      valueListenable: initialized,
      builder: (_, ready, __) => StartupPresentation(app: ready ? app : null),
    ));
    final splash = tester.state(find.byType(StartupSplash));
    await tester.pump(const Duration(seconds: 1));

    initialized.value = true;
    await tester.pump();
    expect(tester.state(find.byType(StartupSplash)), same(splash));

    destination.value = 1;
    await tester.pump(const Duration(seconds: 3));
    expect(tester.state(find.byType(StartupSplash)), same(splash));
    expect(find.byType(CircularProgressIndicator), findsNothing);

    destination.value = 2;
    await tester.pump();
    await tester.pump();
    final fade = find.byKey(const ValueKey('startup'));
    expect(tester.widget<AnimatedOpacity>(fade).opacity, 0);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(StartupSplash), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(StartupSplash), findsNothing);
    expect(find.text('Sayfa hazır').hitTestable(), findsOneWidget);

    destination.value = 0;
    await tester.pump();
    await tester.pump();
    expect(find.byType(StartupSplash), findsOneWidget);

    destination.value = 2;
    await tester.pump();
    expect(find.byType(StartupSplash), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.byType(StartupSplash), findsNothing);
  });
}
