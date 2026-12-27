import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/theme/app_theme.dart';
import 'package:gym_app/features/member/member_notifications_screen.dart';

void main() {
  for (final width in [320.0, 360.0]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('bildirim filtreleri ve okundu işlemleri $width / $scale',
          (tester) async {
        tester.view.physicalSize = Size(width, 820);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final now = DateTime.now();
        final marked = <String>['old'];
        List<Map<String, dynamic>> rows() => [
              for (final (id, type, title) in const [
                ('message', 'pt_message', 'Yeni PT mesajı'),
                ('booking', 'pt_appointment_request', 'Yeni randevu'),
                ('old', 'membership_expiry', 'Üyelik hatırlatması'),
              ])
                {
                  'id': id,
                  'event_type': type,
                  'title': title,
                  'body': 'Bildirim ayrıntıları bu alanda görünür.',
                  'created_at': (id == 'old'
                          ? now.subtract(const Duration(days: 1))
                          : now)
                      .toIso8601String(),
                  'read_at': marked.contains(id) ? now.toIso8601String() : null,
                },
            ];
        await tester.pumpWidget(MaterialApp(
          theme: AppTheme.dark,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: NotificationInboxScreen(
            loadNotifications: () async => rows(),
            markNotificationRead: (id) async => marked.add(id),
          ),
        ));
        await tester.pumpAndSettle();

        Future<void> tapLabel(String text) async {
          final label = find.text(text).hitTestable();
          if (label.evaluate().isEmpty) {
            await tester.scrollUntilVisible(label, 90);
          }
          await tester.tap(label);
          await tester.pumpAndSettle();
        }

        expect(find.text('2 YENİ'), findsOneWidget);
        await tapLabel('Mesajlar');
        expect(find.text('Yeni PT mesajı'), findsOneWidget);
        expect(find.text('Yeni randevu'), findsNothing);
        await tapLabel('Okundu işaretle →');
        expect(marked, ['old', 'message']);
        await tester.drag(find.byType(ListView), const Offset(0, 450));
        await tester.pumpAndSettle();
        await tapLabel('Randevular');
        expect(find.text('Yeni PT mesajı'), findsNothing);
        expect(find.text('Yeni randevu'), findsOneWidget);
        await tapLabel('Tümünü Okundu Say');
        expect(marked, ['old', 'message', 'booking']);
        expect(find.text('0 YENİ'), findsOneWidget);
        await tapLabel('Okunmamış');
        expect(find.text('Bu filtrede bildirim yok'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
