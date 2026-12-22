import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/staff/staff_member_detail_screen.dart';

Map<String, dynamic> _log({
  required DateTime at,
  required String exercise,
  int set = 1,
  int reps = 10,
  num weight = 40,
}) =>
    {
      'performed_at': at.toIso8601String(),
      'set_number': set,
      'reps': reps,
      'weight': weight,
      'exercises': {'name': exercise},
    };

void main() {
  testWidgets('PT detail renders each section as a separate card',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: StaffMemberDetailScreen(
        memberId: 'member-1',
        memberName: 'Ayşe Yılmaz',
        isPt: true,
        loadPrograms: (_) async => [
          {
            'id': 'p1',
            'name': 'Güç Planı',
            'active': true,
            'starts_on': '2026-12-01',
            'ends_on': '2026-12-31',
          },
          {
            'id': 'p2',
            'name': 'Kardiyo Planı',
            'active': false,
            'starts_on': '2026-11-01',
            'ends_on': '2026-11-30',
          },
        ],
        loadWorkoutLogs: (_) async => [
          _log(at: DateTime(2026, 12, 22, 9, 30), exercise: 'Bench press'),
          _log(
              at: DateTime(2026, 12, 22, 9, 35),
              exercise: 'Bench press',
              set: 2,
              weight: 45),
          _log(
              at: DateTime(2026, 12, 21, 18),
              exercise: 'Row',
              reps: 12,
              weight: 20),
        ],
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('DANIŞAN'), findsOneWidget);
    for (final title in [
      'Kişiye özel program oluştur',
      'Aktif program',
      'Gelişim ve ölçüm takibi',
      'Haftalık hizmet planı',
      'Paylaşılan aktivite',
      'Son antrenman kayıtları',
    ]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(find.byType(Card), findsAtLeastNWidgets(7));
    expect(find.byType(Image), findsNothing);

    // Workout records stay collapsed until the summary card is opened.
    expect(find.text('Bench press'), findsNothing);
    expect(find.text('22 Aralık 2026'), findsNothing);
  });

  testWidgets('last workout card opens date-grouped records and closes again',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: StaffMemberDetailScreen(
        memberId: 'member-1',
        memberName: 'Ayşe Yılmaz',
        isPt: true,
        loadPrograms: (_) async => [],
        loadWorkoutLogs: (_) async => [
          _log(at: DateTime(2026, 12, 22, 9, 30), exercise: 'Bench press'),
          _log(
              at: DateTime(2026, 12, 22, 9, 35),
              exercise: 'Bench press',
              set: 2,
              weight: 45),
          _log(
              at: DateTime(2026, 12, 21, 18),
              exercise: 'Row',
              reps: 12,
              weight: 20),
        ],
      ),
    ));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Son antrenman kayıtları'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Son antrenman kayıtları'));
    await tester.pumpAndSettle();

    expect(find.text('22 Aralık 2026'), findsOneWidget);
    expect(find.text('21 Aralık 2026'), findsOneWidget);
    expect(find.text('2 kayıt'), findsOneWidget);
    expect(find.text('Bench press'), findsNWidgets(2));
    expect(find.text('Row'), findsOneWidget);

    await tester.ensureVisible(find.text('Son antrenman kayıtları'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Son antrenman kayıtları'));
    await tester.pumpAndSettle();

    expect(find.text('Bench press'), findsNothing);
    expect(find.text('22 Aralık 2026'), findsNothing);
  });

  testWidgets('active program card summarises and expands all programs',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: StaffMemberDetailScreen(
        memberId: 'member-1',
        memberName: 'Ayşe Yılmaz',
        isPt: true,
        loadPrograms: (_) async => [
          {
            'id': 'p1',
            'name': 'Güç Planı',
            'active': true,
            'starts_on': '2026-12-01',
            'ends_on': '2026-12-31',
          },
          {
            'id': 'p2',
            'name': 'Kardiyo Planı',
            'active': false,
            'starts_on': '2026-11-01',
            'ends_on': '2026-11-30',
          },
        ],
        loadWorkoutLogs: (_) async => [],
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('Güç Planı'), findsOneWidget);
    expect(find.text('Kardiyo Planı'), findsNothing);

    await tester.ensureVisible(find.text('Aktif program'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aktif program'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Güç Planı'), findsNWidgets(2));
    expect(find.text('Kardiyo Planı'), findsOneWidget);
    expect(find.text('AKTİF'), findsOneWidget);
    expect(find.text('PASİF'), findsOneWidget);
  });

  testWidgets('PT detail fits a narrow screen with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(1.5)),
        child: child!,
      ),
      home: StaffMemberDetailScreen(
        memberId: 'member-1',
        memberName: 'Ayşe Yılmaz',
        isPt: true,
        loadPrograms: (_) async => [],
        loadWorkoutLogs: (_) async => [],
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Son antrenman kayıtları'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dietitian detail keeps nutrition actions and expandable records',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: StaffMemberDetailScreen(
        memberId: 'member-2',
        memberName: 'Diyet Danışan',
        isPt: false,
        loadMeals: (_) async => [
          {
            'meal_type': 'Kahvaltı',
            'description': 'Yulaf ve meyve',
            'eaten_at': DateTime(2026, 12, 22, 8).toIso8601String(),
          },
        ],
        loadWater: (_) async => [
          {
            'amount_ml': 250,
            'logged_at': DateTime(2026, 12, 22, 9).toIso8601String()
          },
        ],
      ),
    ));
    await tester.pumpAndSettle();

    for (final title in [
      'Kişiye özel beslenme planı oluştur',
      'Beslenme planı geçmişi',
      'Beslenme hedeflerini düzenle',
      'Öğün kayıtları',
      'Su tüketimi',
    ]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(find.text('Kahvaltı'), findsNothing);

    await tester.ensureVisible(find.text('Öğün kayıtları'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Öğün kayıtları'));
    await tester.pumpAndSettle();
    expect(find.text('Kahvaltı'), findsOneWidget);
    expect(find.text('Yulaf ve meyve'), findsOneWidget);

    await tester.ensureVisible(find.text('Su tüketimi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Su tüketimi'));
    await tester.pumpAndSettle();
    expect(find.text('250 ml'), findsOneWidget);
  });
}
