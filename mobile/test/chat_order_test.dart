import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/member/chat_order.dart';

void main() {
  test('server timestamps are ordered across senders and time zones', () {
    final messages = <Map<String, dynamic>>[
      {'id': 'old', 'created_at': '2026-12-18T11:00:00Z'},
      {'id': 'new', 'created_at': '2026-12-18T14:03:00+03:00'},
      {'id': 'middle', 'created_at': '2026-12-18T11:01:00Z'},
    ];
    expect(newestMessagesFirst(messages).map((m) => m['id']), ['new', 'middle', 'old']);
    expect(messages.first['id'], 'old');
  });

  test('equal timestamps have stable ordering; invalid timestamps go last', () {
    final messages = <Map<String, dynamic>>[
      {'id': 'a', 'created_at': '2026-12-18T11:00:00Z'},
      {'id': 'b', 'created_at': '2026-12-18T11:00:00Z'},
      {'id': 'c', 'created_at': null},
    ];
    expect(newestMessagesFirst(messages).map((m) => m['id']), ['b', 'a', 'c']);
  });
}
