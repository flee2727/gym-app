import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/member/member_profile_header.dart';

void main() {
  testWidgets('profile header handles narrow layout and large accessible text', (tester) async {
    await tester.binding.setSurfaceSize(const Size(280, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var edits = 0;
    var picks = 0;
    await tester.pumpWidget(MaterialApp(home: MediaQuery(
      data: const MediaQueryData(size: Size(280, 600), textScaler: TextScaler.linear(2)),
      child: Scaffold(body: ListView(padding: const EdgeInsets.all(18), children: [
        MemberProfileHeader(name: 'Uzun İsimli Bir H2H Fitness Üyesi',
          email: 'uzunepostaadresi@example.com',
          onEdit: () => edits++, onPhoto: () => picks++),
      ])),
    )));
    expect(tester.takeException(), isNull);
    expect(find.text('Uİ'), findsOneWidget);
    await tester.tap(find.byTooltip('Profil fotoğrafı seç'));
    expect(picks, 1);
    final editButton = find.widgetWithText(OutlinedButton, 'Profili düzenle');
    await tester.scrollUntilVisible(editButton, 150, scrollable: find.byType(Scrollable));
    await tester.ensureVisible(editButton);
    await tester.pumpAndSettle();
    expect(editButton.hitTestable(), findsOneWidget);
    await tester.tap(editButton);
    await tester.pump();
    expect(edits, 1);
    expect(tester.takeException(), isNull);
  });
}
