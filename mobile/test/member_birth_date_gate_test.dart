import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/onboarding/member_birth_date_gate.dart';

void main() {
  testWidgets('first sign-in asks for a date and proceeds after saving',
      (tester) async {
    DateTime? recorded;
    await tester.pumpWidget(MaterialApp(
      home: MemberBirthDateGate(
        loadSaved: () async => false,
        saveDate: (date) async => recorded = date,
        onSignOut: () {},
        child: const Text('Üyelik adımları'),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Doğum tarihin'), findsOneWidget);
    expect(find.text('Üyelik adımları'), findsNothing);

    await tester.tap(find.text('Doğum tarihini gir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '09/15/2000');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydet ve devam et'));
    await tester.pumpAndSettle();

    expect(recorded, DateTime(2000, 9, 15));
    expect(find.text('Üyelik adımları'), findsOneWidget);
  });

  testWidgets('a returning member with a date skips the form', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: MemberBirthDateGate(
        loadSaved: () async => true,
        saveDate: (_) async => throw StateError('Unexpected save'),
        onSignOut: () {},
        child: const Text('Üyelik adımları'),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Doğum tarihin'), findsNothing);
    expect(find.text('Üyelik adımları'), findsOneWidget);
  });
}
