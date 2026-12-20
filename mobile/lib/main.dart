import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/services/firebase_startup.dart';
import 'core/services/password_recovery_store.dart';
import 'core/services/push_device_service.dart';
import 'core/services/push_background.dart';
import 'core/services/push_navigation.dart';
import 'features/auth/auth_repository.dart';

StreamSubscription<Uri>? _deepLinkSubscription;
final Set<String> _handledAuthLinks = <String>{};

bool _isPasswordRecoveryLink(Uri uri) {
  final parameters = <String, String>{...uri.queryParameters};
  if (uri.fragment.isNotEmpty) {
    try {
      parameters.addAll(Uri.splitQueryString(uri.fragment));
    } on FormatException {
      // Ignore malformed optional fragment parameters.
    }
  }
  return parameters['type'] == 'recovery';
}

Future<void> _handleAuthLink(Uri uri) async {
  if (uri.scheme != 'h2hfitness' || uri.host != 'login-callback') return;
  // app_links can surface the initial link both from the stream and getInitialLink.
  if (!_handledAuthLinks.add(uri.toString())) return;

  var isRecovery = _isPasswordRecoveryLink(uri);
  if (!isRecovery) {
    try {
      isRecovery = await PasswordRecoveryStore.isPending();
    } catch (_) {}
  }
  if (isRecovery) AuthRepository.passwordRecoveryPending = true;
  try {
    await Supabase.instance.client.auth.getSessionFromUrl(uri);
  } catch (_) {
    if (isRecovery) AuthRepository.passwordRecoveryPending = false;
    // Invalid or expired confirmation links are handled by the normal sign-in flow.
  }
  if (isRecovery) {
    try {
      await PasswordRecoveryStore.clear();
    } catch (_) {}
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppConfig.initializeSupabase();

  if (AppConfig.isConfigured) {
    final appLinks = AppLinks();
    _deepLinkSubscription = appLinks.uriLinkStream.listen(
      _handleAuthLink,
      onError: (Object error, StackTrace stack) {
        debugPrint('Deep link error: $error');
      },
    );
    try {
      final initialLink = await appLinks.getInitialLink();
      if (initialLink != null) await _handleAuthLink(initialLink);
    } catch (_) {
      // A missing initial link is normal when the app is opened directly.
    }
  }

  final firebaseReady = await FirebaseStartup.initialize();
  if (firebaseReady) {
    FirebaseMessaging.onBackgroundMessage(pushBackgroundHandler);
  }
  runApp(const ProviderScope(child: GymApp()));
  if (firebaseReady) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(() async {
        await FirebaseStartup.requestNotificationPermission();
        if (AppConfig.isConfigured) {
          PushDeviceService.instance.start(Supabase.instance.client);
          PushNavigation.start(Supabase.instance.client);
        }
      }());
    });
  }
}
