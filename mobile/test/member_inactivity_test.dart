import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/owner/member_inactivity.dart';

void main() {
  final now = DateTime.utc(2026, 12, 21, 12);
  test('prior visits are flagged only beyond fourteen days', () {
    expect(isMemberInactive(now: now, lastVisit: now.subtract(const Duration(days: 14)), registeredAt: null), isFalse);
    expect(isMemberInactive(now: now, lastVisit: now.subtract(const Duration(days: 14, seconds: 1)), registeredAt: null), isTrue);
  });
  test('never visited members are flagged at fourteen days after registration', () {
    expect(isMemberInactive(now: now, lastVisit: null, registeredAt: now.subtract(const Duration(days: 13))), isFalse);
    expect(isMemberInactive(now: now, lastVisit: null, registeredAt: now.subtract(const Duration(days: 14))), isTrue);
    expect(isMemberInactive(now: now, lastVisit: null, registeredAt: null), isFalse);
  });
}
