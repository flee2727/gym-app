import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'firebase_startup.dart';

class PushDeviceService with WidgetsBindingObserver {
  PushDeviceService._();
  static final instance = PushDeviceService._();
  SupabaseClient? _client;
  StreamSubscription<String>? _tokens;
  StreamSubscription<AuthState>? _auth;
  String? _registeredToken;
  String? _registeredUser;
  Future<void> _queue = Future.value();
  bool _signingOut = false;
  String? _sessionUser;
  bool _rotateToken = false;

  void start(SupabaseClient client) {
    if (_client != null || !FirebaseStartup.isReady) return;
    _client = client;
    _sessionUser = client.auth.currentUser?.id;
    WidgetsBinding.instance.addObserver(this);
    _tokens = FirebaseMessaging.instance.onTokenRefresh.listen((_) => sync());
    _auth = client.auth.onAuthStateChange.listen((state) {
      final nextUser = state.session?.user.id;
      if (_sessionUser != null && _sessionUser != nextUser) {
        _rotateToken = true;
      }
      _sessionUser = nextUser;
      if (state.session == null) {
        _registeredToken = null;
        _registeredUser = null;
        return;
      }
      _signingOut = false;
      sync();
    });
    sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) sync();
  }

  Future<void> sync() {
    _queue = _queue.then((_) => _sync());
    return _queue;
  }

  Future<void> _sync() async {
    try {
      final client = _client;
      final uid = client?.auth.currentUser?.id;
      if (client == null || uid == null || _signingOut) return;
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.getNotificationSettings();
      if (settings.authorizationStatus != AuthorizationStatus.authorized &&
          settings.authorizationStatus != AuthorizationStatus.provisional) return;
      final ios = defaultTargetPlatform == TargetPlatform.iOS;
      if (ios && await messaging.getAPNSToken() == null) return;
      if (_rotateToken) {
        await messaging.deleteToken();
        _rotateToken = false;
      }
      final token = await messaging.getToken();
      if (token == null || token.length < 20 || token.length > 4096 ||
          _signingOut || client.auth.currentUser?.id != uid) return;
      await client.from('push_devices').upsert({
        'user_id': uid,
        'token': token,
        'platform': ios ? 'ios' : 'android',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'token');
      final old = _registeredToken;
      if (old != null && old != token && _registeredUser == uid &&
          client.auth.currentUser?.id == uid) {
        await client.from('push_devices').delete().eq('token', old).eq('user_id', uid);
      }
      _registeredToken = token;
      _registeredUser = uid;
    } catch (error) {
      debugPrint('Push device registration failed: ${error.runtimeType}');
    }
  }

  Future<void> unregisterBeforeSignOut() async {
    if (_client == null || !FirebaseStartup.isReady) return;
    _signingOut = true;
    await _queue;
    try {
      final client = _client!;
      final uid = client.auth.currentUser?.id;
      final token = _registeredToken ?? await FirebaseMessaging.instance.getToken();
      if (uid != null && token != null) {
        await client.from('push_devices').delete().eq('token', token).eq('user_id', uid);
      }
    } catch (error) {
      debugPrint('Push device removal failed: ${error.runtimeType}');
    }
    try {
      await FirebaseMessaging.instance.deleteToken();
    } catch (error) {
      debugPrint('Push token removal failed: ${error.runtimeType}');
    }
    _registeredToken = null;
    _registeredUser = null;
  }
}
