import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/theme/app_theme.dart';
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

Future<void> _initializeApp() async {
  await AppConfig.initializeSupabase();

  if (AppConfig.isConfigured) {
    final appLinks = AppLinks();
    _deepLinkSubscription = appLinks.uriLinkStream.listen(_handleAuthLink);
    try {
      final initialLink = await appLinks.getInitialLink().timeout(const Duration(seconds: 3), onTimeout: () => null);
      if (initialLink != null) await _handleAuthLink(initialLink);
    } catch (_) {
      // A missing initial link is normal when the app is opened directly.
    }
  }

}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: _Bootstrap()));
}

class _Bootstrap extends StatefulWidget {
  const _Bootstrap();
  @override
  State<_Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<_Bootstrap> {
  late final Future<void> initialization = _initializeApp();

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: initialization,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.done && !snapshot.hasError) return const GymApp();
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        home: Scaffold(body: Center(child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.bolt, size: 44),
            const SizedBox(height: 12),
            const Text('H2H FITNESS', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
            const SizedBox(height: 20),
            if (snapshot.hasError)
              const Text('Başlatılamadı. Bağlantıyı kontrol edip uygulamayı yeniden aç.', textAlign: TextAlign.center)
            else ...[
              const CircularProgressIndicator(),
              const SizedBox(height: 12),
              const Text('Bağlantı hazırlanıyor…'),
            ],
          ]),
        ))),
      );
    },
  );
}

