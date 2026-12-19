import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'push_configuration.dart';

/// No Firebase project secrets are embedded in the application. Only public
/// client configuration is supplied at build time, and opt-in is per account.
class PushService {
  PushService._();
  static final instance = PushService._();
  PushClientConfiguration? get _configuration => PushClientConfiguration.current;
  bool get configured => _configuration != null;
  Future<FirebaseApp>? _initializing;
  StreamSubscription<String>? _refresh;
  String? _activeUser;
  String? _token;
  String _key(String uid) => 'push_opt_in_$uid';
  String _registeredKey(String uid) => 'push_registered_token_$uid';

  Future<FirebaseApp> _init() async {
    final c = _configuration;
    if (c == null) throw StateError('Device notification configuration missing');
    try {
      return await (_initializing ??= Firebase.initializeApp(options: FirebaseOptions(
        apiKey: c.apiKey, appId: c.appId, messagingSenderId: c.senderId,
        projectId: c.projectId, iosBundleId: c.iosBundleId,
      )));
    } catch (_) {
      _initializing = null; // Allow a later retry after a transient failure.
      rethrow;
    }
  }

  Future<bool> enabled(String uid) async =>
      (await SharedPreferences.getInstance()).getBool(_key(uid)) ?? false;

  /// Check only the current account's cached device registration. A network
  /// error is distinct from a missing registration; never expose the token.
  Future<bool?> registered(String uid) async {
    if (!configured) return false;
    final db = Supabase.instance.client;
    if (db.auth.currentUser?.id != uid) return null;
    try {
      final token = (await SharedPreferences.getInstance())
          .getString(_registeredKey(uid));
      if (token == null) return false;
      final rows = await db.from('push_devices').select('platform')
          .eq('user_id', uid).eq('token', token).limit(1)
          .timeout(const Duration(seconds: 5));
      return db.auth.currentUser?.id == uid ? rows.isNotEmpty : null;
    } catch (_) {
      return null;
    }
  }

  bool _permitted(NotificationSettings settings) =>
      settings.authorizationStatus == AuthorizationStatus.authorized ||
      settings.authorizationStatus == AuthorizationStatus.provisional;

  /// APNs registration is asynchronous; do not request an FCM token before
  /// Apple's token is present. Bound the wait and cancel if the account changes.
  Future<bool> _ready(FirebaseMessaging messaging, String uid) async {
    final db = Supabase.instance.client;
    if (_configuration?.platform != 'ios') return db.auth.currentUser?.id == uid;
    for (var i = 0; i < 20; i++) {
      if (db.auth.currentUser?.id != uid) return false;
      if (await messaging.getAPNSToken() != null) return true;
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
    return false;
  }

  Future<bool> enable() async {
    if (!configured) return false;
    final db = Supabase.instance.client;
    final uid = db.auth.currentUser?.id;
    if (uid == null) return false;
    await _init();
    final m = FirebaseMessaging.instance;
    final permission = await m.requestPermission(alert: true, badge: true, sound: true);
    if (!_permitted(permission) || db.auth.currentUser?.id != uid) return false;
    if (!await _ready(m, uid)) {
      throw StateError('Device notification token not ready');
    }
    await m.setAutoInitEnabled(true);
    final token = await m.getToken();
    if (token == null || db.auth.currentUser?.id != uid) return false;
    await _register(uid, token);
    await (await SharedPreferences.getInstance()).setBool(_key(uid), true);
    _listen(uid);
    return true;
  }

  Future<void> _register(String uid, String token) async {
    final db = Supabase.instance.client;
    final c = _configuration;
    if (c == null || db.auth.currentUser?.id != uid) {
      throw StateError('Account changed');
    }
    final prefs = await SharedPreferences.getInstance();
    final old = prefs.getString(_registeredKey(uid)) ??
        (_activeUser == uid ? _token : null);
    if (old != null && old != token) {
      await db.from('push_devices').delete().eq('user_id', uid).eq('token', old);
    }
    if (db.auth.currentUser?.id != uid) throw StateError('Account changed');
    await db.from('push_devices').upsert({
      'user_id': uid, 'token': token, 'platform': c.platform,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
    await prefs.setString(_registeredKey(uid), token);
    _token = token;
    _activeUser = uid;
  }

  void _listen(String uid) {
    unawaited(_refresh?.cancel());
    _refresh = FirebaseMessaging.instance.onTokenRefresh.listen((token) async {
      if (_activeUser != uid || Supabase.instance.client.auth.currentUser?.id != uid) return;
      try { await _register(uid, token); } catch (_) {}
    });
  }

  Future<void> restore(String uid) async {
    if (!configured) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool(_key(uid)) ?? false)) {
        if (prefs.getString(_registeredKey(uid)) != null &&
            Supabase.instance.client.auth.currentUser?.id == uid) {
          await disable(); // Retry removal if an earlier opt-out was offline.
        }
        return;
      }
      await _init();
      if (Supabase.instance.client.auth.currentUser?.id != uid) return;
      final m = FirebaseMessaging.instance;
      if (!_permitted(await m.getNotificationSettings())) {
        await disable();
        return;
      }
      if (!await _ready(m, uid)) return;
      await m.setAutoInitEnabled(true);
      final token = await m.getToken();
      if (token != null && Supabase.instance.client.auth.currentUser?.id == uid) {
        await _register(uid, token);
        _listen(uid);
      }
    } catch (_) {}
  }

  Future<void> disable({bool preservePreference = false}) async {
    final db = Supabase.instance.client;
    final uid = db.auth.currentUser?.id;
    final previousToken = _activeUser == uid ? _token : null;
    _activeUser = null;
    _token = null;
    await _refresh?.cancel();
    _refresh = null;
    final prefs = await SharedPreferences.getInstance();
    final wasEnabled = uid != null && (prefs.getBool(_key(uid)) ?? false);
    final cached = uid == null ? null : prefs.getString(_registeredKey(uid));
    if (uid != null && !preservePreference) await prefs.setBool(_key(uid), false);
    if (!configured || (!wasEnabled && cached == null && _initializing == null)) return;

    // Delete the known registration even if Apple has not yet returned a
    // fresh APNs token. Keep its cache until the server confirms removal.
    var token = cached ?? previousToken;
    try {
      if (uid != null && token == null) {
        await _init();
        final m = FirebaseMessaging.instance;
        if (_configuration?.platform != 'ios' || await m.getAPNSToken() != null) {
          token = await m.getToken();
        }
      }
      if (uid != null && token != null && db.auth.currentUser?.id == uid) {
        await db.from('push_devices').delete().eq('user_id', uid)
            .eq('token', token).timeout(const Duration(seconds: 5));
        await prefs.remove(_registeredKey(uid));
      }
    } finally {
      await _init();
      final m = FirebaseMessaging.instance;
      await m.setAutoInitEnabled(false);
      try { await m.deleteToken(); } catch (_) {}
    }
  }
}

Future<void> signOutWithPush(SupabaseClient client) async {
  try { await PushService.instance.disable(preservePreference: true).timeout(const Duration(seconds: 8)); }
  catch (_) {}
  await client.auth.signOut();
}
