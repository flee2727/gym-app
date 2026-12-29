import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/onboarding/member_birth_date_gate.dart';

void main() {
  testWidgets('first sign-in asks for a date and proceeds after saving',
      (tester) async {
    DateTime? recorded;
    final status = Completer<bool>();
    var signedOut = false;
    await tester.pumpWidget(MaterialApp(
      home: MemberBirthDateGate(
        loadSaved: () => status.future,
        saveDate: (date) async => recorded = date,
        onSignOut: () => signedOut = true,
        child: const Text('Üyelik adımları'),
      ),
    ));
    expect(find.text('Doğum tarihin'), findsNothing);
    status.complete(false);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Doğum tarihin'), findsOneWidget);
    await tester.tap(find.text('Çıkış yap'));
    expect(signedOut, isTrue);
    expect(find.text('Üyelik adımları'), findsNothing);

    await tester.tap(find.text('Doğum tarihini gir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '09/15/2000');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Beyanına göre 18 yaş ve üzerindesin.'), findsOneWidget);
    await tester.tap(find.text('Kaydet ve devam et'));
    await tester.pumpAndSettle();

    expect(recorded, DateTime(2000, 9, 15));
    expect(find.text('Üyelik adımları'), findsOneWidget);
  });

  testWidgets('a returning member never sees the form while checking',
      (tester) async {
    final status = Completer<bool>();
    await tester.pumpWidget(MaterialApp(
      home: MemberBirthDateGate(
        loadSaved: () => status.future,
        saveDate: (_) async => throw StateError('Unexpected save'),
        onSignOut: () {},
        child: const Text('Üyelik adımları'),
      ),
    ));
    expect(find.text('Doğum tarihin'), findsNothing);
    expect(find.text('Üyelik adımları'), findsNothing);
    status.complete(true);
    await tester.pumpAndSettle();
    expect(find.text('Doğum tarihin'), findsNothing);
    expect(find.text('Üyelik adımları'), findsOneWidget);
  });
}
