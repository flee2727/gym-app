/// Result of a notification tap.
class PushNavigationIntent {
  const PushNavigationIntent({this.notificationId});

  /// Server notification id carried in the push payload, when valid.
  final String? notificationId;
}

final _notificationIdPattern = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

/// Returns the server notification id only when it is a safe UUID.
String? validNotificationId(Object? raw) =>
    raw is String && _notificationIdPattern.hasMatch(raw) ? raw : null;

/// Pure routing rules for push taps so they can be unit tested without Firebase.
class PushClickRouter {
  PushClickRouter({this.maxSeen = 200});

  final int maxSeen;
  final Set<String> _seen = <String>{};

  /// Returns null for signed-out sessions and duplicate deliveries.
  ///
  /// The notification id is preferred over the FCM message id: a retried
  /// delivery can carry a new message id for the same notification row.
  PushNavigationIntent? route({
    String? messageId,
    Map<String, dynamic> data = const {},
    required bool signedIn,
  }) {
    if (!signedIn) return null;
    final notificationId = validNotificationId(data['notification_id']);
    final dedupeKey = notificationId ?? messageId;
    if (dedupeKey is String && dedupeKey.isNotEmpty) {
      if (!_seen.add(dedupeKey)) return null;
      if (_seen.length > maxSeen) _seen.remove(_seen.first);
    }
    return PushNavigationIntent(notificationId: notificationId);
  }

  void reset() => _seen.clear();
}
