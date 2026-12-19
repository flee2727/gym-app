import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/startup_splash.dart';
import 'core/config/app_config.dart';
import 'features/auth/auth_repository.dart';

// Kept for the app lifetime so the auth deep-link listener stays subscribed.
// ignore: unused_element
StreamSubscription<Uri>? _deepLinkSubscription;
final _handledAuthLinks = <int>{};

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
  if (!_handledAuthLinks.add(uri.toString().hashCode)) return;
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
  // Start the native link lookup alongside Supabase initialization.
  final appLinks = AppConfig.isConfigured ? AppLinks() : null;
  final initial = appLinks?.getInitialLink().then<Uri?>((value) => value,
    onError: (Object _, StackTrace __) => null);
  await AppConfig.initializeSupabase();
  if (appLinks != null) {
    _deepLinkSubscription ??= appLinks.uriLinkStream.listen(_handleAuthLink);
    if (initial != null) {
      final link = await initial.timeout(const Duration(milliseconds: 750), onTimeout: () => null);
      if (link != null) {
        await _handleAuthLink(link);
      } else {
        // If the platform responds late, still process a recovery link.
        unawaited(initial.then((uri) async { if (uri != null) await _handleAuthLink(uri); }));
      }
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
  bool _introComplete = false;
  bool _introScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_introScheduled) return;
    _introScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ??
          WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;
      if (!reduceMotion) await Future<void>.delayed(const Duration(milliseconds: 850));
      if (mounted) setState(() => _introComplete = true);
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: initialization,
    builder: (context, snapshot) {
      if (_introComplete && snapshot.connectionState == ConnectionState.done && !snapshot.hasError) return const GymApp();
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        home: StartupSplash(
          message: snapshot.hasError ? 'Başlatılamadı. Bağlantını kontrol et.' : 'Bağlantı hazırlanıyor…',
          failed: snapshot.hasError,
        ),
      );
    },
  );
}

