import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/services/firebase_startup.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/startup_splash.dart';
import 'core/services/push_device_service.dart';
import 'core/services/push_background.dart';
import 'core/services/push_navigation.dart';
import 'features/auth/google_sign_in.dart';
import 'features/auth/password_recovery.dart';

Future<bool> _initialize() async {
  await AppConfig.initializeSupabase();
  if (AppConfig.isConfigured) {
    final auth = Supabase.instance.client.auth;
    await passwordRecovery.restore(auth.currentSession?.user.id);
    final appLinks = AppLinks();
    final handled = <Uri>{};

    Future<void> handleLink(Uri? uri) async {
      if (uri == null ||
          uri.scheme != 'h2hfitness' ||
          uri.host != 'login-callback' ||
          !handled.add(uri)) return;
      if (isGoogleSignInLink(uri)) {
        if (passwordRecovery.phase != RecoveryPhase.idle) return;
        if (!hasGoogleSignInCode(uri)) {
          googleSignInLinkFailed.value = true;
          return;
        }
        // The shared callback keeps the recovery gate in place if the
        // authorization code belongs to a password-reset flow.
      }
      await passwordRecovery.handleLink(uri, auth.getSessionFromUrl);
    }

    await handleLink(await appLinks.getInitialLink().then<Uri?>(
          (uri) => uri,
          onError: (Object _, StackTrace __) => null,
        ));
    appLinks.uriLinkStream.asyncMap(handleLink).listen(
          (_) {},
          onError: (Object _, StackTrace __) {},
        );
  }

  final firebaseReady = await FirebaseStartup.initialize();
  if (firebaseReady) {
    FirebaseMessaging.onBackgroundMessage(pushBackgroundHandler);
  }

  return firebaseReady;
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final reduceMotion = WidgetsBinding
      .instance.platformDispatcher.accessibilityFeatures.disableAnimations;
  final minimum = reduceMotion
      ? Future<void>.value()
      : Future<void>.delayed(StartupSplash.minimumDuration);
  final startup = _initialize().then((firebaseReady) async {
    await minimum;
    return firebaseReady;
  });
  var pushStarted = false;
  runApp(ProviderScope(
    child: FutureBuilder(
      future: startup,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            !snapshot.hasError) {
          if (snapshot.data == true && !pushStarted) {
            pushStarted = true;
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
          return const GymApp();
        }
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.warm,
          home: StartupSplash(
            message: snapshot.hasError ? 'Uygulama başlatılamadı.' : null,
          ),
        );
      },
    ),
  ));
}
