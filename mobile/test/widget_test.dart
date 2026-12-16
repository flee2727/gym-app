import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/app.dart';

void main() {
  testWidgets('startup screen renders project identity', (tester) async {
    await tester.pumpWidget(const GymApp());
    expect(find.text('GYM APP'), findsOneWidget);
    expect(find.text('Proje iskeleti hazır.'), findsOneWidget);
  });
}
