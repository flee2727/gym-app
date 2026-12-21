/// Result of a notification tap.
class PushNavigationIntent {
  const PushNavigationIntent({this.notificationId});

  /// Server notification id carried in the push payload, when valid.
  final String? notificationId;
}

/// Pure routing rules for push taps so they can be unit tested without Firebase.
class PushClickRouter {
  PushClickRouter({this.maxSeen = 200});

  final int maxSeen;
  final Set<String> _seen = <String>{};
  static final _uuid = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  /// Returns null for signed-out sessions and duplicate deliveries.
  PushNavigationIntent? route({
    String? messageId,
    Map<String, dynamic> data = const {},
    required bool signedIn,
  }) {
    if (!signedIn) return null;
    final dedupeKey = messageId ?? data['notification_id'];
    if (dedupeKey is String && dedupeKey.isNotEmpty) {
      if (!_seen.add(dedupeKey)) return null;
      if (_seen.length > maxSeen) _seen.remove(_seen.first);
    }
    final raw = data['notification_id'];
    final id = raw is String && _uuid.hasMatch(raw) ? raw : null;
    return PushNavigationIntent(notificationId: id);
  }

  void reset() => _seen.clear();
}
