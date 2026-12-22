import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'firebase_startup.dart';
import 'push_registration.dart';

class PushDeviceService with WidgetsBindingObserver {
  PushDeviceService._();
  static final instance = PushDeviceService._();

  static const _deviceIdKey = 'push_device_id';
  static final _deviceIdPattern = RegExp(r'^[A-Za-z0-9_-]{16,128}$');

  SupabaseClient? _client;
  PushRegistrationController? _controller;
  bool _started = false;

  void start(SupabaseClient client) {
    if (_started || !FirebaseStartup.isReady) return;
    _started = true;
    _client = client;

    final controller = PushRegistrationController(
      tokens: _FirebasePushTokenSource(),
      registrar: _SupabasePushRegistrar(client),
      deviceId: _loadOrCreateDeviceId,
      isIos: defaultTargetPlatform == TargetPlatform.iOS,
      onDiagnostic: (message) => debugPrint(message),
    );
    _controller = controller;
    controller.attachSession(client.auth.currentUser?.id);
    WidgetsBinding.instance.addObserver(this);

    FirebaseMessaging.instance.onTokenRefresh.listen(
      (_) => controller.onTokenRefreshed(),
      onError: (Object error) =>
          debugPrint('Push token refresh failed: ${error.runtimeType}'),
    );
    client.auth.onAuthStateChange.listen(
      (state) => controller.onSessionChanged(state.session?.user.id),
      onError: (Object error) =>
          debugPrint('Push auth listener failed: ${error.runtimeType}'),
    );
    unawaited(controller.sync());
  }

  Future<String> _loadOrCreateDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_deviceIdKey);
    if (stored != null && _deviceIdPattern.hasMatch(stored)) return stored;
    final random = Random.secure();
    final bytes = List<int>.generate(18, (_) => random.nextInt(256));
    final created = base64UrlEncode(bytes).replaceAll('=', '');
    await prefs.setString(_deviceIdKey, created);
    return created;
  }

  Future<void> sync() async {
    if (_controller == null) {
      final client = _client;
      if (client != null) start(client);
    }
    await _controller?.sync();
  }

  Future<void> unregisterBeforeSignOut() async {
    final controller = _controller;
    if (controller == null) {
      try {
        await FirebaseMessaging.instance.deleteToken();
      } catch (error) {
        debugPrint('Push token removal failed: ${error.runtimeType}');
      }
      return;
    }
    await controller.unregisterBeforeSignOut();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller?.onAppResumed();
    }
  }
}

class _FirebasePushTokenSource implements PushTokenSource {
  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  @override
  Future<PushPermissionStatus> notificationPermission() async {
    final settings = await _messaging.getNotificationSettings();
    return switch (settings.authorizationStatus) {
      AuthorizationStatus.authorized => PushPermissionStatus.authorized,
      AuthorizationStatus.provisional => PushPermissionStatus.provisional,
      AuthorizationStatus.denied => PushPermissionStatus.denied,
      AuthorizationStatus.notDetermined => PushPermissionStatus.notDetermined,
    };
  }

  @override
  Future<bool> hasApnsToken() async => await _messaging.getAPNSToken() != null;

  @override
  Future<String?> getToken() => _messaging.getToken();

  @override
  Future<void> deleteToken() => _messaging.deleteToken();
}

class _SupabasePushRegistrar implements PushRegistrar {
  _SupabasePushRegistrar(this._client);

  final SupabaseClient _client;

  @override
  String? get currentUserId => _client.auth.currentUser?.id;

  @override
  Future<void> register({
    required String token,
    required String platform,
    required String deviceId,
  }) =>
      _client.rpc('register_push_device', params: {
        'target_token': token,
        'target_platform': platform,
        'target_device_id': deviceId,
      });

  @override
  Future<void> unregister(String token) => _client.rpc(
        'unregister_push_device',
        params: {'target_token': token},
      );
}
