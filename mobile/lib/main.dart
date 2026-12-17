import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'features/auth/auth_repository.dart';

// Kept for the app lifetime so the auth deep-link listener stays subscribed.
// ignore: unused_element
StreamSubscription<Uri>? _deepLinkSubscription;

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
  final isRecovery = _isPasswordRecoveryLink(uri);
  if (isRecovery) AuthRepository.passwordRecoveryPending = true;
  try {
    await Supabase.instance.client.auth.getSessionFromUrl(uri);
  } on AuthException {
    if (isRecovery) AuthRepository.passwordRecoveryPending = false;
    // Invalid or expired confirmation links are handled by the normal sign-in flow.
  } catch (_) {
    if (isRecovery) AuthRepository.passwordRecoveryPending = false;
    // Do not crash app startup if an email link is expired or malformed.
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppConfig.initializeSupabase();

  if (AppConfig.isConfigured) {
    final appLinks = AppLinks();
    _deepLinkSubscription = appLinks.uriLinkStream.listen(_handleAuthLink);
    try {
      final initialLink = await appLinks.getInitialLink();
      if (initialLink != null) await _handleAuthLink(initialLink);
    } catch (_) {
      // A missing initial link is normal when the app is opened directly.
    }
  }

  runApp(const ProviderScope(child: GymApp()));
}
