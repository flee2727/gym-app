import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/services/notification_prompt.dart';

const _notificationId = '11111111-2222-4333-8444-555555555555';
const _secondId = '99999999-8888-4777-8666-555555555555';

void main() {
  test('same notification id with different FCM message ids is shown once',
      () async {
    final controller = NotificationPromptController(
      readState: (_) async => NotificationReadState.unread,
      ledger: InMemoryNotificationPromptLedger(),
    );

    expect(
        await controller.maybeShow(
            notificationId: _notificationId, messageId: 'm1'),
        isTrue);
    expect(
        await controller.maybeShow(
            notificationId: _notificationId, messageId: 'm2'),
        isFalse);
    expect(
        await controller.maybeShow(
            notificationId: _notificationId, messageId: 'm3'),
        isFalse);
  });

  test('already read notifications never toast', () async {
    final controller = NotificationPromptController(
      readState: (_) async => NotificationReadState.read,
      ledger: InMemoryNotificationPromptLedger(),
    );

    expect(
        await controller.maybeShow(
            notificationId: _notificationId, messageId: 'm1'),
        isFalse);
  });

  test('missing notification rows never toast', () async {
    final controller = NotificationPromptController(
      readState: (_) async => NotificationReadState.missing,
      ledger: InMemoryNotificationPromptLedger(),
    );

    expect(
        await controller.maybeShow(
            notificationId: _notificationId, messageId: 'm1'),
        isFalse);
  });

  test(
      'old notifications from before the session are not toasted on first load',
      () async {
    final startedAt = DateTime(2026, 12, 22, 10);
    final controller = NotificationPromptController(
      readState: (_) async => NotificationReadState.unread,
      ledger: InMemoryNotificationPromptLedger(),
    );

    expect(
      await controller.maybeShow(
        notificationId: _notificationId,
        messageId: 'm1',
        sentAt: startedAt.subtract(const Duration(minutes: 5)),
        sessionStartedAt: startedAt,
      ),
      isFalse,
    );
    expect(
      await controller.maybeShow(
        notificationId: _secondId,
        messageId: 'm2',
        sentAt: startedAt.add(const Duration(seconds: 5)),
        sessionStartedAt: startedAt,
      ),
      isTrue,
    );
  });

  test('seen ids persist across controller instances', () async {
    final ledger = InMemoryNotificationPromptLedger();
    final first = NotificationPromptController(
      readState: (_) async => NotificationReadState.unread,
      ledger: ledger,
    );
    expect(
        await first.maybeShow(notificationId: _notificationId, messageId: 'm1'),
        isTrue);

    final restarted = NotificationPromptController(
      readState: (_) async => NotificationReadState.unread,
      ledger: ledger,
    );
    expect(
        await restarted.maybeShow(
            notificationId: _notificationId, messageId: 'm2'),
        isFalse);
  });

  test('read-state failures still allow one toast per notification', () async {
    final controller = NotificationPromptController(
      readState: (_) async => NotificationReadState.unknown,
      ledger: InMemoryNotificationPromptLedger(),
    );

    expect(
        await controller.maybeShow(
            notificationId: _notificationId, messageId: 'm1'),
        isTrue);
    expect(
        await controller.maybeShow(
            notificationId: _notificationId, messageId: 'm2'),
        isFalse);
  });

  test('notifications without an id are not toasted repeatedly', () async {
    final controller = NotificationPromptController(
      readState: (_) async => NotificationReadState.unread,
      ledger: InMemoryNotificationPromptLedger(),
    );

    expect(await controller.maybeShow(messageId: 'm1'), isTrue);
    expect(await controller.maybeShow(messageId: 'm1'), isFalse);
    expect(await controller.maybeShow(), isFalse);
  });

  test('concurrent transports only surface a notification once', () async {
    final controller = NotificationPromptController(
      readState: (_) async => NotificationReadState.unread,
      ledger: InMemoryNotificationPromptLedger(),
    );

    final results = await Future.wait([
      controller.maybeShow(notificationId: _notificationId, messageId: 'push'),
      controller.maybeShow(notificationId: _notificationId, messageId: 'poll'),
      controller.maybeShow(
          notificationId: _notificationId, messageId: 'realtime'),
    ]);

    expect(results.where((shown) => shown).length, 1);
  });
}
