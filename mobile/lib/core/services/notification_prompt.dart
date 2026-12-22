import 'package:shared_preferences/shared_preferences.dart';

/// Read state of an in-app notification row.
enum NotificationReadState { unread, read, missing, unknown }

/// Persistent memory of notification ids that were already surfaced.
///
/// The ledger survives app restarts so a retried push cannot toast the same
/// notification again, even when FCM assigns a new message id.
abstract class NotificationPromptLedger {
  Future<Set<String>> load();
  Future<void> save(Set<String> ids);
}

class SharedPreferencesNotificationPromptLedger
    implements NotificationPromptLedger {
  static const storageKey = 'notification_prompt_seen_v1';

  @override
  Future<Set<String>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(storageKey) ?? const <String>[]).toSet();
  }

  @override
  Future<void> save(Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(storageKey, ids.toList(growable: false));
  }
}

class InMemoryNotificationPromptLedger implements NotificationPromptLedger {
  InMemoryNotificationPromptLedger([Iterable<String> initial = const []])
      : _ids = {...initial};

  final Set<String> _ids;

  @override
  Future<Set<String>> load() async => {..._ids};

  @override
  Future<void> save(Set<String> ids) async {
    _ids
      ..clear()
      ..addAll(ids);
  }
}

/// Single gate for every notification transport (push, poll, realtime).
///
/// A notification is surfaced at most once per notification id, is skipped
/// when it is already read or no longer exists, and is ignored when it was
/// delivered before this app session started. Calls are serialized so two
/// simultaneous transports cannot both decide to show the same row.
class NotificationPromptController {
  NotificationPromptController({
    required Future<NotificationReadState> Function(String notificationId)
        readState,
    NotificationPromptLedger? ledger,
    this.maxSeen = 200,
    this.staleGrace = const Duration(seconds: 30),
  })  : _readState = readState,
        _ledger = ledger ?? SharedPreferencesNotificationPromptLedger();

  static final _uuid = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  final Future<NotificationReadState> Function(String notificationId)
      _readState;
  final NotificationPromptLedger _ledger;
  final int maxSeen;
  final Duration staleGrace;

  final Set<String> _seen = <String>{};
  bool _loaded = false;
  Future<void> _tail = Future<void>.value();

  Future<bool> maybeShow({
    String? notificationId,
    String? messageId,
    DateTime? sentAt,
    DateTime? sessionStartedAt,
  }) {
    final result = _tail.then((_) => _maybeShow(
          notificationId: notificationId,
          messageId: messageId,
          sentAt: sentAt,
          sessionStartedAt: sessionStartedAt,
        ));
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  Future<bool> _maybeShow({
    String? notificationId,
    String? messageId,
    DateTime? sentAt,
    DateTime? sessionStartedAt,
  }) async {
    final key = _keyFor(notificationId, messageId);
    if (key == null) return false;

    await _ensureLoaded();
    if (_seen.contains(key)) return false;

    if (sentAt != null &&
        sessionStartedAt != null &&
        sentAt.isBefore(sessionStartedAt.subtract(staleGrace))) {
      await _remember(key);
      return false;
    }

    if (notificationId != null) {
      final state = await _readState(notificationId);
      if (state == NotificationReadState.read ||
          state == NotificationReadState.missing) {
        await _remember(key);
        return false;
      }
    }

    await _remember(key);
    return true;
  }

  String? _keyFor(String? notificationId, String? messageId) {
    if (notificationId != null && _uuid.hasMatch(notificationId)) {
      return 'n:$notificationId';
    }
    if (messageId != null && messageId.isNotEmpty) return 'm:$messageId';
    return null;
  }

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    try {
      _seen.addAll(await _ledger.load());
    } catch (_) {
      // A storage failure must not block a genuinely new notification.
    }
    _loaded = true;
  }

  Future<void> _remember(String key) async {
    _seen.add(key);
    while (_seen.length > maxSeen && _seen.isNotEmpty) {
      _seen.remove(_seen.first);
    }
    try {
      await _ledger.save(_seen);
    } catch (_) {
      // In-memory dedupe still protects this session.
    }
  }
}
