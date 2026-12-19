import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/member/appointment_slots.dart';
import 'package:gym_app/features/member/program_period.dart';

void main() {
  test('PT slots follow Istanbul published weekday and exclude past/midnight', () {
    final result = publishedAppointmentSlots([
      {'weekday': 1, 'starts_at': '10:00', 'ends_at': '12:00'},
      {'weekday': 1, 'starts_at': '23:00', 'ends_at': '24:00'},
    ], now: DateTime.utc(2026,12,21,7,30), days: 1);
    expect(result, [DateTime.utc(2026,12,21,8)]);
  });
  test('program end works when older backend has no ends_on', () {
    expect(monthlyProgramEnd({'starts_on':'2026-01-31'}), '2026-02-27');
    expect(monthlyProgramEnd({'starts_on':'2026-12-19'}), '2027-01-18');
    expect(programPeriodStatus({'starts_on':'2026-12-01','active':true}, now:DateTime.utc(2027,1,2)), 'Arşiv');
  });
  test('server errors are translated without exposing raw SQL', () {
    expect(appointmentFailureMessage('P0001','Selected time is outside published PT availability'), contains('çalışma saatleri'));
    expect(appointmentFailureMessage('23P01','internal details'), contains('uygun değil'));
  });
}
