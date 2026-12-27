import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/staff/pt_student_detail_screen.dart';

void main() {
  for (final width in [320.0, 360.0]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets(
          'danışan detayı $width genişlikte ve $scale metin ölçeğinde sığar',
          (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: PtStudentDetailScreen(
            memberId: 'fixture',
            memberName: 'Deneme Danışanı',
            loadActiveProgram: () async => 'Kuvvet Programı',
            loadRecentWorkouts: () async => [
              {
                'exercises': {'name': 'Rear Deltoid Fly'},
                'reps': 10,
                'weight': 12,
                'set_number': 2,
                'performed_at': '2026-12-21T12:40:00Z',
              },
            ],
          ),
        ));
        await tester.pumpAndSettle();
        expect(find.text('Kuvvet Programı'), findsOneWidget);
        expect(find.text('Gelişim ve ölçüm takibi'), findsOneWidget);
        final sizes = <Size>{};
        for (final title in [
          'Kişiye özel program',
          'Aktif program',
          'Haftalık hizmet planı',
          'Paylaşılan aktivite',
          'Mesaj gönder',
          'Beslenme takibi',
        ]) {
          final label = find.text(title);
          await tester.scrollUntilVisible(label, 120);
          final tile =
              find.ancestor(of: label, matching: find.byType(InkWell)).first;
          sizes.add(tester.getSize(tile));
        }
        expect(sizes, hasLength(1));

        await tester.scrollUntilVisible(find.text('Rear Deltoid Fly'), 200);
        expect(find.text('10 tekrar'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
