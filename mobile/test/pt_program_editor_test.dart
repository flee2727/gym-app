import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/theme/app_theme.dart';
import 'package:gym_app/features/staff/pt_program_editor_screen.dart';

void main() {
  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Widget editor({Future<void> Function(Map<String, dynamic>)? save}) => PtProgramEditorScreen(
    memberId: 'test-member',
    memberName: 'Test danışan',
    exercisesLoader: () async => [
      {'id': 'example', 'name': 'Test hareketi', 'muscle_group': 'Test'},
    ],
    saveProgram: save,
  );

  Future<void> tapText(WidgetTester tester, String label) async {
    final target = find.text(label);
    if (target.evaluate().isEmpty) await tester.scrollUntilVisible(target, 180, scrollable: find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('exercise dialog can cancel and confirm with a focused field', (tester) async {
    phone(tester);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.dark, home: editor()));
    await tester.pumpAndSettle();
    await tapText(tester, 'Bu güne egzersiz ekle');
    final firstField = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)).first;
    await tester.tap(firstField);
    await tester.pump();
    await tapText(tester, 'Vazgeç');
    expect(tester.takeException(), isNull);
    expect(find.byType(AlertDialog), findsNothing);

    await tapText(tester, 'Bu güne egzersiz ekle');
    await tester.tap(firstField);
    await tester.pump();
    await tester.ensureVisible(find.widgetWithText(TextField, 'Set sayısı'));
    await tester.enterText(find.widgetWithText(TextField, 'Set sayısı'), '1');
    await tester.ensureVisible(find.widgetWithText(TextField, 'Tekrar'));
    await tester.enterText(find.widgetWithText(TextField, 'Tekrar'), '1');
    await tapText(tester, 'Güne ekle');
    expect(find.text('Test hareketi'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('removing a focused day does not dispose its controller early', (tester) async {
    phone(tester);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.dark, home: editor()));
    await tester.pumpAndSettle();
    await tapText(tester, 'Yeni antrenman günü ekle (en fazla 7)');
    final dayField = find.widgetWithText(TextField, 'Gün 2 adı');
    if (dayField.evaluate().isEmpty) await tester.scrollUntilVisible(dayField, 180, scrollable: find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first);
    await tester.ensureVisible(dayField);
    await tester.tap(dayField);
    await tester.pump();
    final remove = find.byIcon(Icons.delete_outline).last;
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Gün 2 adı'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('saving returns success to the opening screen once', (tester) async {
    phone(tester);
    final payloads = <Map<String, dynamic>>[];
    bool? result;
    await tester.pumpWidget(MaterialApp(theme: AppTheme.dark, home: Builder(builder: (context) => Scaffold(
      body: TextButton(onPressed: () async {
        result = await Navigator.of(context).push<bool>(MaterialPageRoute(
          builder: (_) => editor(save: (params) async { payloads.add(params); }),
        ));
      }, child: const Text('Editörü aç')),
    ))));
    await tapText(tester, 'Editörü aç');
    await tester.enterText(find.widgetWithText(TextField, 'Program adı'), 'Test programı');
    await tapText(tester, 'Bu güne egzersiz ekle');
    await tester.ensureVisible(find.widgetWithText(TextField, 'Set sayısı'));
    await tester.enterText(find.widgetWithText(TextField, 'Set sayısı'), '1');
    await tester.ensureVisible(find.widgetWithText(TextField, 'Tekrar'));
    await tester.enterText(find.widgetWithText(TextField, 'Tekrar'), '1');
    await tapText(tester, 'Güne ekle');
    await tapText(tester, 'Programı danışana gönder');
    expect(payloads.length, 1);
    expect(payloads.single['target_member'], 'test-member');
    expect(result, isTrue);
    expect(find.text('Editörü aç'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
