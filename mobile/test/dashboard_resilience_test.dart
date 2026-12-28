import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_app/features/staff/staff_dashboard_screen.dart';
import 'package:gym_app/features/member/member_dashboard_provider.dart';
import 'package:gym_app/features/member/member_attendance_action.dart';
import 'package:gym_app/features/member/member_dashboard_repository.dart';
import 'package:gym_app/features/member/member_home_screen.dart';
import 'package:gym_app/features/member/member_workout_screen.dart';
import 'package:gym_app/features/owner/owner_ai_assistant_screen.dart';
import 'package:gym_app/features/owner/owner_dashboard_screen.dart';
import 'package:gym_app/features/owner/owner_insights_screen.dart';

final program = <String, dynamic>{
  'name': 'Plan', 'active': true,
  'days': [
    {'day_number': 1, 'title': 'Göğüs', 'workout_items': [
      {'id': 'item', 'exercise_id': 'exercise', 'target_sets': 3,
       'target_reps': 10, 'exercises': {'name': 'Bench press'}},
    ]},
  ],
};

void main() {
  for (final width in [320.0, 360.0]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('workout at $width and scale $scale', (tester) async {
        tester.view.physicalSize = Size(width, 720);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: WorkoutProgramScreen(program: program, loadSets: () async => {},
            saveSet: (_, __, ___) async {}),
        ));
        await tester.pumpAndSettle();
        expect(find.text('Bench press'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
      testWidgets('member home at $width and scale $scale', (tester) async {
        tester.view.physicalSize = Size(width, 720);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(ProviderScope(overrides: [
          memberDashboardProvider.overrideWith((ref) async => const MemberDashboard(name: 'Üye', remainingDays: 12)),
          memberPtAccessProvider.overrideWith((ref) async => true),
        ], child: MaterialApp(
          builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
          home: const MemberHomeScreen(attendance: SizedBox.shrink()),
        )));
        await tester.pumpAndSettle();
        expect(find.text('Salon doluluğu'), findsNothing);
        expect(find.text('Programım'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
      testWidgets('owner overview at $width and scale $scale', (tester) async {
        tester.view.physicalSize = Size(width, 720);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(MaterialApp(
          builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
          home: OwnerDashboardScreen(loadMembers: () async => [], loadOccupancy: () async => 30),
        ));
        await tester.pumpAndSettle();
        expect(find.text('Operasyon'), findsWidgets);
        expect(tester.takeException(), isNull);
      });
      testWidgets('trainer navigation at $width and scale $scale', (tester) async {
        tester.view.physicalSize = Size(width, 720);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(MaterialApp(
          builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
          home: StaffDashboardScreen(role: 'pt', loadStudents: () async => [],
            pages: [for (var i = 0; i < 5; i++) Center(child: Text('Sayfa $i'))]),
        ));
        await tester.pumpAndSettle();
        for (final label in ['Danışanlar', 'Takvim', 'Randevular', 'Mesajlar', 'Bildirimler']) {
          expect(find.text(label), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });
      testWidgets('owner assistant keeps state at $width and scale $scale', (tester) async {
        tester.view.physicalSize = Size(width, 720);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
          home: OwnerDashboardScreen(loadMembers: () async => [], loadOccupancy: () async => 0,
            pages: [for (var i = 0; i < 4; i++) Center(child: Text('Sayfa $i')),
              OwnerAiAssistantScreen(reply: (_) async => 'Yanıt hazır')]),
        ));
        await tester.pumpAndSettle();
        expect(find.text('Asistan'), findsOneWidget);
        await tester.tap(find.text('Asistan'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Merhaba');
        await tester.tap(find.byIcon(Icons.send_rounded));
        await tester.pumpAndSettle();
        expect(find.text('Yanıt hazır'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'Taslak mesaj');
        await tester.tap(find.text('Genel'));
        await tester.pumpAndSettle();
        expect(find.text('Yanıt hazır'), findsNothing);
        await tester.tap(find.text('Asistan'));
        await tester.pumpAndSettle();
        expect(find.text('Yanıt hazır'), findsOneWidget);
        expect(find.text('Taslak mesaj'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('member attendance card shows the recorded visit and both actions',
      (tester) async {
    final actions = <bool>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MemberAttendanceAction(
          loader: () async => false,
          action: (inside) async => actions.add(inside),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Salon dışındasın'), findsOneWidget);

    await tester.tap(find.text('Salona Geldim'));
    await tester.pumpAndSettle();
    expect(find.text('Salondasın'), findsOneWidget);
    expect(find.text('Salona girişin kaydedildi.'), findsOneWidget);

    await tester.tap(find.text('Salondan Ayrıldım'));
    await tester.pumpAndSettle();
    expect(find.text('Salon dışındasın'), findsOneWidget);
    expect(actions, [false, true]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('member training card opens from its Programım label',
      (tester) async {
    var opened = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MemberTrainingHero(
          title: 'Antrenmanım',
          subtitle: 'Programım',
          onTap: () => opened++,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Programım'), findsOneWidget);
    await tester.tap(find.descendant(
      of: find.byType(MemberTrainingHero),
      matching: find.byType(InkWell),
    ));
    expect(opened, 1);
  });

  testWidgets('owner assistant sends the selected quick question once',
      (tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final prompts = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: OwnerAiAssistantScreen(reply: (prompt) async {
        prompts.add(prompt);
        return 'Ders özeti hazır.';
      }),
    ));
    const prompt = 'Bugünkü grup derslerini ve doluluklarını özetle.';
    final question = find.text(prompt).hitTestable();
    await tester.scrollUntilVisible(question, 100,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(question);
    await tester.pumpAndSettle();
    expect(prompts, [prompt]);
    expect(find.text('Ders özeti hazır.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('member tracking distinguishes empty results and errors', (tester) async {
    await tester.pumpWidget(MaterialApp(home: OwnerInsightsScreen(loader: () async => [])));
    await tester.pumpAndSettle();
    expect(find.text('Bu grupta üye yok.'), findsWidgets);
    expect(find.text('Takip verileri yüklenemedi'), findsNothing);
    await tester.pumpWidget(MaterialApp(home: OwnerInsightsScreen(
      key: const ValueKey('error'), loader: () async => throw StateError('network'),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Takip verileri yüklenemedi'), findsOneWidget);
    expect(find.text('Bu grupta üye yok.'), findsNothing);
  });

  testWidgets('sets are shown only after success and restored after reopening', (tester) async {
    var count = 0;
    var fail = true;
    Widget screen() => MaterialApp(home: WorkoutProgramScreen(
      program: program,
      loadSets: () async => count == 0 ? {} : {'item': count},
      saveSet: (_, __, ___) async { if (fail) throw StateError('failed'); count++; },
    ));
    Future<void> save() async {
      await tester.tap(find.byTooltip('Set kaydet'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
    }
    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();
    await save();
    expect(find.byIcon(Icons.check_circle), findsNothing);
    expect(count, 0);
    fail = false;
    await save();
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.textContaining('Bugün 1 set'), findsOneWidget);
    await save();
    expect(find.textContaining('Bugün 2 set'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.textContaining('Bugün 2 set'), findsOneWidget);
  });
}
