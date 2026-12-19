import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:gym_app/features/member/member_sport_features_screen.dart';

void main() {
  setUpAll(() async {
    WidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://example.supabase.co',
      anonKey: 'test-anon-key',
    );
  });

  testWidgets('movement library opens while the exercise catalogue loads', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MovementLibraryScreen()));
    expect(find.text('Hareket kütüphanesi'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('daily tips screen displays a useful tip without sign-in data', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: DailyTipsScreen()));
    expect(find.text('BUGÜNÜN ÖNERİSİ'), findsOneWidget);
    expect(find.text('HER GÜN HATIRLA'), findsOneWidget);
    expect(find.text('Dinlenme'), findsWidgets);
  });
}
