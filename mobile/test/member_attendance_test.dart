import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/theme/app_theme.dart';
import 'package:gym_app/features/member/member_attendance_action.dart';

void main() {
  Widget panel({required Future<bool> Function() load, required Future<void> Function(bool) action, Duration timeout = const Duration(seconds: 12)}) =>
    MaterialApp(theme: AppTheme.dark, home: Scaffold(body: MemberAttendanceAction(loader: load, action: action, requestTimeout: timeout)));

  testWidgets('member can check in and out on a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var inside = false;
    final actions = <bool>[];
    await tester.pumpWidget(panel(load: () async => inside, action: (previous) async { actions.add(previous); inside = !previous; }));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('member-attendance-action')));
    await tester.pumpAndSettle();
    expect(find.text('Salondan Ayrıldım'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('member-attendance-action')));
    await tester.pumpAndSettle();
    expect(find.text('Salona Geldim'), findsOneWidget);
    expect(actions, [false, true]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed or timed out status can be retried', (tester) async {
    var calls = 0;
    final pending = Completer<bool>();
    await tester.pumpWidget(panel(load: () => ++calls == 1 ? pending.future : Future.value(false), action: (_) async {}, timeout: const Duration(seconds: 1)));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Tekrar dene'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('member-attendance-action')));
    await tester.pumpAndSettle();
    expect(find.text('Salona Geldim'), findsOneWidget);
    pending.complete(true);
    await tester.pump();
    expect(find.text('Salona Geldim'), findsOneWidget);
  });
}
