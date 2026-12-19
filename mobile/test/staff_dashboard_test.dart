import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/theme/app_theme.dart';
import 'package:gym_app/features/staff/staff_dashboard_screen.dart';

void main() {
  void narrowPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Widget panel({
    Future<List<Map<String, dynamic>>> Function()? students,
    Future<Map<String, dynamic>?> Function()? presence,
    Future<void> Function(bool)? action,
  }) => MaterialApp(
    theme: AppTheme.dark,
    home: StaffDashboardScreen(
      role: 'pt',
      studentsLoader: students ?? () async => [],
      programsLoader: () async => [],
      presenceLoader: presence ?? () async => null,
      presenceAction: action,
    ),
  );

  testWidgets('narrow trainer panel renders even while students are loading', (tester) async {
    narrowPhone(tester);
    final pending = Completer<List<Map<String, dynamic>>>();
    await tester.pumpWidget(panel(students: () => pending.future));
    await tester.pump();
    expect(find.text('Antrenör çalışma alanı'), findsOneWidget);
    expect(find.text('Buradayım'), findsOneWidget);
    expect(tester.takeException(), isNull);
    pending.complete([]);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Danışan listen henüz boş'), 200);
    expect(find.text('Danışan listen henüz boş'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('trainer can check in and out without overflowing the card', (tester) async {
    narrowPhone(tester);
    var present = false;
    final actions = <bool>[];
    await tester.pumpWidget(panel(
      presence: () async => present ? {'id': 'test', 'checked_in_at': '2026-12-18T10:00:00Z'} : null,
      action: (current) async { actions.add(current); present = !current; },
    ));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('pt-presence-action')));
    await tester.tap(find.byKey(const ValueKey('pt-presence-action')));
    await tester.pumpAndSettle();
    expect(find.text('Salondan Ayrıldım'), findsOneWidget);
    expect(find.text('Salon durumun yöneticiye bildirildi.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byKey(const ValueKey('pt-presence-action')));
    await tester.tap(find.byKey(const ValueKey('pt-presence-action')));
    await tester.pumpAndSettle();
    expect(find.text('Buradayım'), findsOneWidget);
    expect(actions, [false, true]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed student and presence requests leave the panel usable', (tester) async {
    narrowPhone(tester);
    var presenceCalls = 0;
    await tester.pumpWidget(panel(
      students: () async => throw StateError('unavailable'),
      presence: () async {
        if (++presenceCalls == 1) throw StateError('unavailable');
        return null;
      },
    ));
    await tester.pumpAndSettle();
    expect(find.text('Antrenör çalışma alanı'), findsOneWidget);
    expect(find.text('Durum doğrulanamadı'), findsOneWidget);
    expect(find.text('Buradayım'), findsNothing);
    await tester.ensureVisible(find.byKey(const ValueKey('pt-presence-action')));
    await tester.tap(find.byKey(const ValueKey('pt-presence-action')));
    await tester.pumpAndSettle();
    expect(find.text('Buradayım'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Danışanlar yüklenemedi.'), 200);
    expect(find.text('Yeniden yükle'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
