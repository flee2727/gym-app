import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/app.dart';

void main() {
  testWidgets('shows setup guidance when Supabase is not configured', (tester) async {
    await tester.pumpWidget(const GymApp());
    expect(find.textContaining('Supabase bağlantısı ayarlanmamış'), findsOneWidget);
  });
}
