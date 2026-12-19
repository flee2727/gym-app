import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/theme/app_theme.dart';
import 'package:gym_app/features/staff/weekly_service_plan_screen.dart';

void main() {
  test('Monday date calculation crosses week and year boundaries', () {
    expect(mondayOf(DateTime(2026, 1, 1)), DateTime(2025, 12, 29));
    expect(mondayOf(DateTime(2026, 12, 20)), DateTime(2026, 12, 14));
    expect(weekDayLabels.length, 7);
  });

  test('calendar month includes boundary weeks and clips repeated days', () {
    final month=DateTime(2026,1);
    final weeks=serviceMonthWeeks(month);
    expect(weeks.first,DateTime(2025,12,29));
    expect(weeks.last,DateTime(2026,1,26));
    final first=serviceMonthWeekValues(weeks.first,month,List.filled(7,'PT görüşmesi'),List.filled(7,'10:00'));
    expect(first['days'],['','','','PT görüşmesi','PT görüşmesi','PT görüşmesi','PT görüşmesi']);
    expect(first['times']!.take(3),['','','']);
    final last=serviceMonthWeekValues(weeks.last,month,List.filled(7,'PT görüşmesi'),List.filled(7,'10:00'));
    expect(last['days']!.last,'');
    expect(last['times']!.last,'');
  });

  testWidgets('monthly editor shows seven days and saves selected appointments', (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    List<String>? savedDays;
    List<String>? savedTimes;
    await tester.pumpWidget(MaterialApp(theme: AppTheme.dark, home: Builder(builder: (context) => Scaffold(
      body: TextButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => WeeklyServicePlanEditor(title: 'Test üye', onSave: (days, times) async {
          savedDays = days; savedTimes = times;
        }),
      )), child: const Text('Programı aç')),
    ))));
    await tester.tap(find.text('Programı aç'));
    await tester.pumpAndSettle();
    expect(find.text('Aylık program ata'), findsOneWidget);
    expect(find.text('Pazartesi'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('weekday-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salon randevusu').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Pazar'), 220);
    expect(find.text('Pazar'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Programı kaydet'), 150);
    await tester.tap(find.text('Programı kaydet'));
    await tester.pumpAndSettle();
    expect(savedDays, ['Salon randevusu', '', '', '', '', '', '']);
    expect(savedTimes, List.filled(7, ''));
    expect(find.text('Programı aç'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
