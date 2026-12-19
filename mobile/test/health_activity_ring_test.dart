import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/member/health_activity_ring.dart';

void main() {
  testWidgets('Circular summary distinguishes zero from missing data',
      (tester) async {
    Future<void> show(int? steps) => tester.pumpWidget(MaterialApp(
          home: Scaffold(body: HealthActivityRing(steps: steps)),
        ));
    await show(null);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('Adım verisi şu anda yok'), findsOneWidget);
    await show(0);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('Adım verisi şu anda yok'), findsNothing);
    await show(1234);
    expect(find.text('1234'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Circular summary fits narrow screens and larger text',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(280, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(2)),
        child: child!,
      ),
      home: const Scaffold(
        body: Padding(
          padding: EdgeInsets.all(36),
          child: HealthActivityRing(steps: 1234, refreshing: true),
        ),
      ),
    ));
    expect(find.text('1234'), findsOneWidget);
    expect(find.text('Veriler yenileniyor…'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
