import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum RecoveryPhase { idle, verifying, required, invalid }

final passwordRecovery = PasswordRecovery();

class PasswordRecovery extends ChangeNotifier {
  static const _storageKey = 'password_recovery_session';
  static const _unverified = '';

  late final _preferences = SharedPreferences.getInstance();
  RecoveryPhase _phase = RecoveryPhase.idle;
  Future<void>? _accountAction;
  String? _verifiedUserId;

  RecoveryPhase get phase => _phase;

  void _setPhase(RecoveryPhase phase) {
    if (_phase == phase) return;
    _phase = phase;
    if (phase != RecoveryPhase.required) _verifiedUserId = null;
    notifyListeners();
  }

  Future<void> _persist(String? userId) async {
    final preferences = await _preferences;
    final saved = userId == null
        ? await preferences.remove(_storageKey)
        : await preferences.setString(_storageKey, userId);
    if (!saved) throw StateError('Could not save password recovery state.');
  }

  Future<void> restore(String? userId) async {
    final stored = (await _preferences).getString(_storageKey);
    if (stored == null) return;
    if (stored.isNotEmpty && stored == userId) {
      _verifiedUserId = userId;
      _setPhase(RecoveryPhase.required);
    } else {
      _setPhase(RecoveryPhase.invalid);
    }
  }

  Future<void> handleLink(
    Uri uri,
    Future<AuthSessionUrlResponse> Function(Uri) exchange,
  ) async {
    final accountAction = _accountAction;
    if (accountAction != null) {
      await accountAction.then<void>((_) {},
          onError: (Object _, StackTrace __) {});
    }
    _setPhase(RecoveryPhase.verifying);
    try {
      // Block the saved session before exchanging the link, even if the app
      // closes between Supabase storing the session and the exchange returning.
      await _persist(_unverified);
      final response = await exchange(uri);
      if (response.redirectType == AuthChangeEvent.passwordRecovery.name ||
          _isRecoveryLink(uri)) {
        await requirePassword(response.session.user.id);
      } else {
        await _clear();
      }
    } catch (_) {
      _setPhase(RecoveryPhase.invalid);
    }
  }

  Future<void> requirePassword(String userId) async {
    _setPhase(RecoveryPhase.verifying);
    try {
      await _persist(userId);
      _verifiedUserId = userId;
      _setPhase(RecoveryPhase.required);
    } catch (_) {
      _setPhase(RecoveryPhase.invalid);
    }
  }

  Future<void> complete(String? userId, Future<void> Function() update) async {
    if (_phase != RecoveryPhase.required ||
        userId == null ||
        userId != _verifiedUserId) {
      throw StateError('Password recovery is not ready.');
    }
    await _finish(update);
  }

  Future<void> cancel(Future<void> Function() signOut) => _finish(signOut);

  Future<void> _finish(Future<void> Function() action) async {
    if (_accountAction != null) return;
    final result = Future<void>.sync(action).then((_) => _clear());
    _accountAction = result;
    try {
      await result;
    } finally {
      _accountAction = null;
    }
  }

  Future<void> _clear() async {
    await _persist(null);
    _setPhase(RecoveryPhase.idle);
  }

  static bool _isRecoveryLink(Uri uri) {
    if (uri.queryParameters['type'] == 'recovery') return true;
    try {
      return Uri.splitQueryString(uri.fragment)['type'] == 'recovery';
    } on FormatException {
      return false;
    }
  }
}
