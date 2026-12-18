import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/member/membership_countdown.dart';

void main() {
  test('remaining day drops at Türkiye midnight regardless of UTC time', () {
    final end = DateTime.parse('2027-01-17T12:00:00+03:00');
    expect(membershipDaysRemaining(end, DateTime.parse('2026-12-18T23:59:59+03:00')), 30);
    expect(membershipDaysRemaining(end, DateTime.parse('2026-12-18T21:00:00Z')), 29);
  });
  test('expiry cannot show negative days and last day stays active until expiry', () {
    final start = DateTime.parse('2026-12-18T12:00:00Z');
    final end = DateTime.parse('2027-01-17T09:00:00Z');
    final last = DateTime.parse('2027-01-17T08:59:00Z');
    expect(membershipCountdownLabel('active', start, end, last), 'Son gün');
    expect(membershipStatusLabel('active', start, end, end), 'Süresi doldu');
    expect(membershipDaysRemaining(end, end.add(const Duration(days: 5))), 0);
    expect(membershipCountdownLabel('frozen', start, end, last), 'Donduruldu');
  });
}
