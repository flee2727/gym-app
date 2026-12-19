import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/member/member_workout_screen.dart';
import 'package:gym_app/features/member/member_notifications_screen.dart';
import 'package:gym_app/features/member/program_period.dart';

void main() {
  test('monthly plan uses inclusive end and Istanbul day boundary', () {
    final plan = {'active': true, 'starts_on': '2026-12-19', 'ends_on': '2027-01-18'};
    expect(programPeriodStatus(plan, now: DateTime.utc(2026,12,18,20)), 'Yaklaşan');
    expect(programPeriodStatus(plan, now: DateTime.utc(2026,12,18,21)), 'Aktif');
    expect(programPeriodStatus(plan, now: DateTime.utc(2027,1,18,20)), 'Aktif');
    expect(programPeriodStatus(plan, now: DateTime.utc(2027,1,18,21)), 'Arşiv');
    expect(programPeriodLabel(plan), '19.12.2026 – 18.01.2027');
  });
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
