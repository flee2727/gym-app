import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/theme/app_theme.dart';
import 'package:gym_app/core/widgets/dated_activity_list.dart';
import 'package:gym_app/features/owner/owner_audit_history_screen.dart';

void main() {
  testWidgets('audit history groups local dates and filters on a narrow screen',
      (tester) async {
    tester.view.physicalSize = const Size(320, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 17);
    final earlier = DateTime(now.year, now.month, now.day - 1, 17);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.warm,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(1.5)),
        child: child!,
      ),
      home: OwnerAuditHistoryScreen(loadRecords: () async {
        return [
          for (final (action, resource, date) in [
            ('create', 'profile', today),
            ('staff_role_revoked', 'profile', earlier),
            ('insert', 'announcements', earlier),
          ])
            {
              'action': action,
              'resource_type': resource,
              'created_at': date.toUtc().toIso8601String(),
              'actor_name': 'Salon yöneticisi',
            },
        ];
      }),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('Bugün,'), findsOneWidget);
    expect(find.byType(ActivityDayCard), findsNWidgets(2));
    expect(find.text('Personel oluşturuldu'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Duyuru'));
    await tester.pumpAndSettle();
    expect(find.byType(ActivityDayCard), findsOneWidget);
    expect(find.text('Personel oluşturuldu'), findsNothing);
    expect(find.text('Duyuru oluşturuldu'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Üyelik'));
    await tester.pumpAndSettle();
    expect(find.text('Bu kategoride kayıt bulunmuyor.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
