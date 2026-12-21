import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/utils/membership_selection.dart';

Map<String, dynamic> row(String id, String start, String end, {String status = 'active'}) => {
  'id': id,
  'starts_at': start,
  'ends_at': end,
  'status': status,
};

void main() {
  final now = DateTime.utc(2026, 12, 20, 12);

  test('prefers a current membership over a later future membership', () {
    final rows = [
      row('current', '2026-12-01T00:00:00+00:00', '2026-12-31T00:00:00+00:00'),
      row('future', '2026-12-25T00:00:00+00:00', '2027-01-25T00:00:00+00:00'),
    ];

    expect(selectPreferredMembership(rows, now: now)?['id'], 'current');
  });

  test('ignores ended memberships when an active one exists', () {
    final rows = [
      row('ended', '2026-10-01T00:00:00+00:00', '2026-11-01T00:00:00+00:00'),
      row('current', '2026-11-01T00:00:00+00:00', '2026-12-31T00:00:00+00:00'),
    ];

    expect(selectPreferredMembership(rows, now: now)?['id'], 'current');
  });

  test('falls back to the latest ending membership when none are current', () {
    final rows = [
      row('old', '2026-01-01T00:00:00+00:00', '2026-02-01T00:00:00+00:00'),
      row('latest', '2026-02-01T00:00:00+00:00', '2026-03-01T00:00:00+00:00'),
    ];

    expect(selectPreferredMembership(rows, now: now)?['id'], 'latest');
  });

  test('returns null when there are no memberships', () {
    expect(selectPreferredMembership(const [], now: now), isNull);
  });
}
