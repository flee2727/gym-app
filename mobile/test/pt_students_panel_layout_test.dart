import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/staff/pt_students_panel.dart';

void main() {
  for (final width in [320.0, 360.0]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('danışanlar paneli $width genişlikte ve $scale ölçekte sığar',
          (tester) async {
        tester.view.physicalSize = Size(width, 780);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
              body: PtStudentsPanel(
            students: const [
              {
                'id': 'test',
                'full_name': 'Deneme Danışanı',
                'phone': '000 000 00 00'
              }
            ],
            onRefresh: () async {},
            loadSummary: (_) async => (
              weeklyDays: 2,
              program: 'Güç programı',
              latest: DateTime(2026, 12, 21),
            ),
          )),
        ));
        await tester.pumpAndSettle();
        expect(find.text('2 antrenman günü'), findsOneWidget);
        expect(find.text('Güç programı'), findsOneWidget);
        expect(find.text('Mesaj'), findsOneWidget);
        expect(find.text('Program'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
