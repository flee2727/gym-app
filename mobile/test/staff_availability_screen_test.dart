import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/member/staff_availability_screen.dart';

void main() {
  testWidgets('published hours follow salon time and update at the boundaries',
      (tester) async {
    var now = DateTime.utc(2026, 12, 28, 4, 25); // Monday, 07:25 in Türkiye.
    await tester.pumpWidget(MaterialApp(
      home: StaffAvailabilityScreen(
        now: () => now,
        loadHours: () async => [
          {
            'weekday': DateTime.monday,
            'starts_at': '09:00:00',
            'ends_at': '17:00:00',
            'profiles': {'full_name': 'Örnek eğitmen'},
          },
          {
            'weekday': DateTime.tuesday,
            'starts_at': '09:00:00',
            'ends_at': '17:00:00',
            'profiles': {'full_name': 'Başka eğitmen'},
          },
        ],
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('Çalışma saati dışında'), findsNWidgets(2));
    expect(find.text('Aktif'), findsNothing);

    now = DateTime.utc(2026, 12, 28, 6);
    await tester.pump(const Duration(minutes: 1));
    expect(find.textContaining('Çalışma saati içinde'), findsOneWidget);
    expect(find.textContaining('Çalışma saati dışında'), findsOneWidget);

    now = DateTime.utc(2026, 12, 28, 14);
    await tester.pump(const Duration(minutes: 1));
    expect(find.textContaining('Çalışma saati dışında'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
