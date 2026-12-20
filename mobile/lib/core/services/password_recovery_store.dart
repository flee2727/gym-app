import 'package:shared_preferences/shared_preferences.dart';

class PasswordRecoveryStore {
  PasswordRecoveryStore._();

  static const _key = 'h2h_password_recovery_requested_at';
  static const _maxAge = Duration(hours: 2);

  static Future<void> markRequested() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_key, DateTime.now().toUtc().millisecondsSinceEpoch);
  }

  static Future<bool> isPending() async {
    final prefs = await SharedPreferences.getInstance();
    final requestedAt = prefs.getInt(_key);
    if (requestedAt == null) return false;
    final elapsed = DateTime.now().toUtc().millisecondsSinceEpoch - requestedAt;
    if (elapsed < 0 || elapsed > _maxAge.inMilliseconds) {
      await prefs.remove(_key);
      return false;
    }
    return true;
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
