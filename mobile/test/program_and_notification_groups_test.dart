import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/member/member_workout_screen.dart';
import 'package:gym_app/features/member/member_notifications_screen.dart';

void main() {
  test('program groups follow assigned exercise order and retain unknown groups', () {
    final groups = groupProgramExercises([
      {'id': 'third', 'sort_order': 2, 'exercises': {'muscle_group': 'Omuz'}},
      {'id': 'second', 'sort_order': 1, 'exercises': {'muscle_group': 'Göğüs'}},
      {'id': 'first', 'sort_order': 0, 'exercises': {'muscle_group': 'Omuz'}},
      {'id': 'fourth', 'sort_order': 3, 'exercises': null},
    ]);
    expect(groups.keys, ['Omuz', 'Göğüs', 'Diğer hareketler']);
    expect(groups['Omuz']!.map((item) => item['id']), ['first', 'third']);
    expect(groups['Diğer hareketler']!.single['id'], 'fourth');
  });

  test('notification categories retain unknown and future event types', () {
    expect(notificationCategory('membership_expiry'), 'Üyelik');
    expect(notificationCategory('pt_appointment_request'), 'Randevular');
    expect(notificationCategory('workout_program_assigned'), 'Programlar');
    expect(notificationCategory('pt_message'), 'Mesajlar');
    expect(notificationCategory('community_event'), 'Duyurular');
    expect(notificationCategory('unknown'), 'Diğer');
    expect(notificationCategory(null), 'Diğer');
  });
}
