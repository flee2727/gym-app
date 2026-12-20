import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/startup_splash.dart';
import 'features/auth/password_recovery.dart';

Future<void> _initializeApp() async {
  if (!AppConfig.isConfigured) return;

  final appLinks = kIsWeb ? null : AppLinks();
  // On mobile we own the callback so we can lock navigation before Supabase
  // emits the new session. Web retains the SDK's URL cleanup and callback.
  final initial = appLinks?.getInitialLink().then<Uri?>(
        (uri) => uri,
        onError: (Object _, StackTrace __) => null,
      );
  await AppConfig.initializeSupabase();

  final auth = Supabase.instance.client.auth;
  await passwordRecovery.restore(auth.currentSession?.user.id);

  if (appLinks == null) {
    auth.onAuthStateChange.listen((state) async {
      final user = state.session?.user;
      if (state.event == AuthChangeEvent.passwordRecovery && user != null) {
        await passwordRecovery.requirePassword(user.id);
      }
    }, onError: (Object _, StackTrace __) {});
    return;
  }

  final handledLinks = <Uri>{};
  Future<void> handleLink(Uri? uri) async {
    if (uri == null ||
        uri.scheme != 'h2hfitness' ||
        uri.host != 'login-callback' ||
        !handledLinks.add(uri)) {
      return;
    }
    await passwordRecovery.handleLink(uri, auth.getSessionFromUrl);
  }

  await handleLink(await initial);
  appLinks.uriLinkStream.asyncMap(handleLink).listen(
        (_) {},
        onError: (Object _, StackTrace __) {},
      );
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
          WidgetsBinding.instance.platformDispatcher.accessibilityFeatures
              .disableAnimations;
      if (!reduceMotion) {
        await Future<void>.delayed(StartupSplash.minimumDuration);
      }
      if (mounted) setState(() => _introComplete = true);
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
        future: initialization,
        builder: (context, snapshot) {
          if (_introComplete &&
              snapshot.connectionState == ConnectionState.done &&
              !snapshot.hasError) {
            return const GymApp();
          }
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.dark,
            home: StartupSplash(
              message: snapshot.hasError
                  ? 'Başlatılamadı. Bağlantını kontrol et.'
                  : null,
            ),
          );
        },
      );
}
