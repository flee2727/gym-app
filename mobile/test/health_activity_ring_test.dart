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
    expect(find.text('—'), findsWidgets);
    expect(find.text('Adım verisi şu anda yok'), findsOneWidget);
    await show(0);
    expect(find.text('0'), findsWidgets);
    expect(find.text('Adım verisi şu anda yok'), findsNothing);
    await show(1234);
    expect(find.text('1.234'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Optional readings appear separately without goals', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(
      body: HealthActivityRing(steps: 1200, distanceMeters: 750, restingHeartRate: 71, heartRate: 82, sleepMinutes: 440),
    )));
    expect(find.text('0,75 km'), findsOneWidget);
    expect(find.text('71 atım/dk'), findsOneWidget);
    expect(find.text('Son mesafe kaydı'), findsOneWidget);
    expect(find.text('82 atım/dk'), findsOneWidget);
    expect(find.text('7 sa 20 dk'), findsOneWidget);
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
          child: HealthActivityRing(steps: 1234, distanceMeters: 12000, restingHeartRate: 71, heartRate: 82, sleepMinutes: 440, refreshing: true),
        ),
      ),
    ));
    expect(find.text('1.234'), findsWidgets);
    await tester.ensureVisible(find.text('Veriler yenileniyor…'));
    expect(find.text('Veriler yenileniyor…'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
