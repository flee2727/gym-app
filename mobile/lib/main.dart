import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'features/auth/auth_repository.dart';

StreamSubscription<Uri>? _deepLinkSubscription;

Future<void> _handleAuthLink(Uri uri) async {
  if (uri.scheme != 'h2hfitness' || uri.host != 'login-callback') return;
  try {
    await Supabase.instance.client.auth.getSessionFromUrl(uri);
  } on AuthException {
    // Invalid or expired confirmation links are handled by the normal sign-in flow.
  } catch (_) {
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
