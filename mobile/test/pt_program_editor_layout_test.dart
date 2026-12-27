import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/theme/app_theme.dart';
import 'package:gym_app/features/staff/pt_program_editor_screen.dart';

void main() {
  for (final width in [320.0, 360.0]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('PT program formu $width genişlikte, $scale metinle',
          (tester) async {
        tester.view.physicalSize = Size(width, 780);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(MaterialApp(
          theme: AppTheme.dark,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: PtProgramEditorScreen(
            memberId: 'test-member',
            memberName: 'Deneme Danışanı',
            loadExercises: () async => [
              {'id': 'row', 'name': 'Upright Row', 'muscle_group': 'Omuz'},
            ],
          ),
        ));
        await tester.pumpAndSettle();
        expect(find.text('Program Bilgisi'), findsOneWidget);
        final form = find.byType(Scrollable).first;
        final firstDay = find.text('Gün 1: Pazartesi');
        await tester.scrollUntilVisible(firstDay, 100, scrollable: form);
        expect(firstDay, findsOneWidget);

        final addDay = find.text('Yeni antrenman günü ekle');
        await tester.scrollUntilVisible(addDay, 100, scrollable: form);
        await tester.tap(addDay);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text('Gün 2: Salı'), 100,
            scrollable: form);

        final send = find.text('Programı danışana gönder');
        await tester.scrollUntilVisible(send, 100, scrollable: form);
        await tester.tap(send);
        await tester.pumpAndSettle();
        expect(
            find.textContaining('Program adı, her günün adı'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
