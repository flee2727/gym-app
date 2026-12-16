import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/member/member_sport_features_screen.dart';

void main() {
  testWidgets('movement library is available without member records', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MovementLibraryScreen()));
    expect(find.text('Hangi hareket nereyi çalıştırır?'), findsOneWidget);
    expect(find.text('Squat'), findsOneWidget);
    expect(find.text('Ön bacak • Kalça'), findsOneWidget);
  });

  testWidgets('daily tips screen displays a useful tip without sign-in data', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: DailyTipsScreen()));
    expect(find.text('BUGÜNÜN ÖNERİSİ'), findsOneWidget);
    expect(find.text('HER GÜN HATIRLA'), findsOneWidget);
    expect(find.text('Dinlenme'), findsOneWidget);
  });
}
