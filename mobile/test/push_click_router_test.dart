import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/services/push_click_router.dart';

void main() {
  const notificationId = '11111111-2222-4333-8444-555555555555';

  test('signed-out taps are ignored', () {
    final router = PushClickRouter();

    final intent = router.route(
      messageId: 'm1',
      data: const {'notification_id': notificationId},
      signedIn: false,
    );

    expect(intent, isNull);
  });

  test('valid notification id is forwarded to the inbox', () {
    final router = PushClickRouter();

    final intent = router.route(
      messageId: 'm1',
      data: const {'notification_id': notificationId},
      signedIn: true,
    );

    expect(intent, isNotNull);
    expect(intent!.notificationId, notificationId);
  });

  test('missing or malformed notification id still opens the inbox', () {
    final router = PushClickRouter();

    final missing = router.route(messageId: 'm1', signedIn: true);
    final malformed = router.route(
      messageId: 'm2',
      data: const {'notification_id': '../../admin'},
      signedIn: true,
    );

    expect(missing, isNotNull);
    expect(missing!.notificationId, isNull);
    expect(malformed, isNotNull);
    expect(malformed!.notificationId, isNull);
  });

  test('duplicate deliveries are routed once', () {
    final router = PushClickRouter();

    expect(
      router.route(messageId: 'same', data: const {}, signedIn: true),
      isNotNull,
    );
    expect(
      router.route(messageId: 'same', data: const {}, signedIn: true),
      isNull,
    );
  });

  test('same notification id with different message ids is routed once', () {
    final router = PushClickRouter();

    expect(
      router.route(
        messageId: 'retry-1',
        data: const {'notification_id': notificationId},
        signedIn: true,
      ),
      isNotNull,
    );
    expect(
      router.route(
        messageId: 'retry-2',
        data: const {'notification_id': notificationId},
        signedIn: true,
      ),
      isNull,
    );
  });

  test('notification id deduplicates when the message id is missing', () {
    final router = PushClickRouter();

    expect(
      router.route(
        data: const {'notification_id': notificationId},
        signedIn: true,
      ),
      isNotNull,
    );
    expect(
      router.route(
        data: const {'notification_id': notificationId},
        signedIn: true,
      ),
      isNull,
    );
  });

  test('reset clears the dedupe memory', () {
    final router = PushClickRouter();
    router.route(messageId: 'same', signedIn: true);

    router.reset();

    expect(router.route(messageId: 'same', signedIn: true), isNotNull);
  });

  test('old message ids are evicted at the memory bound', () {
    final router = PushClickRouter(maxSeen: 2);
    router.route(messageId: 'm1', signedIn: true);
    router.route(messageId: 'm2', signedIn: true);
    router.route(messageId: 'm3', signedIn: true);

    expect(router.route(messageId: 'm1', signedIn: true), isNotNull);
  });
}
