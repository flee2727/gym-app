import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/auth/google_sign_in.dart';
import 'package:gym_app/features/auth/password_recovery.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final callback = Uri.parse('h2hfitness://login-callback/?code=example');
  final session = Session(
    accessToken: 'test-session',
    tokenType: 'bearer',
    user: const User(
      id: 'member',
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      createdAt: '2026-12-20',
    ),
  );

  TestWidgetsFlutterBinding.ensureInitialized();

  late PasswordRecovery recovery;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    recovery = PasswordRecovery();
  });

  test('code-only recovery keeps the app locked until the new password saves',
      () async {
    final response = Completer<AuthSessionUrlResponse>();
    final exchangeStarted = Completer<void>();
    final handle = recovery.handleLink(callback, (_) {
      exchangeStarted.complete();
      return response.future;
    });

    expect(recovery.phase, RecoveryPhase.verifying);
    await exchangeStarted.future;
    final reopenedDuringExchange = PasswordRecovery();
    await reopenedDuringExchange.restore(session.user.id);
    expect(reopenedDuringExchange.phase, RecoveryPhase.invalid);

    response.complete(AuthSessionUrlResponse(
      session: session,
      redirectType: AuthChangeEvent.passwordRecovery.name,
    ));
    await handle;
    expect(recovery.phase, RecoveryPhase.required);
    final reopened = PasswordRecovery();
    await reopened.restore(session.user.id);
    expect(reopened.phase, RecoveryPhase.required);

    final passwordWrite = Completer<void>();
    final update =
        reopened.complete(session.user.id, () => passwordWrite.future);
    expect(reopened.phase, RecoveryPhase.required);
    passwordWrite.completeError(const AuthException('Password not accepted'));
    await expectLater(update, throwsA(isA<AuthException>()));
    expect(reopened.phase, RecoveryPhase.required);

    await reopened.complete(session.user.id, () async {});
    expect(reopened.phase, RecoveryPhase.idle);
    final reopenedAfterSave = PasswordRecovery();
    await reopenedAfterSave.restore(session.user.id);
    expect(reopenedAfterSave.phase, RecoveryPhase.idle);
  });

  test('an expired callback stays locked until the user signs out', () async {
    await recovery.handleLink(callback, (_) async {
      throw const AuthException('Expired');
    });
    expect(recovery.phase, RecoveryPhase.invalid);

    final signOut = Completer<void>();
    final cancel = recovery.cancel(() => signOut.future);
    expect(recovery.phase, RecoveryPhase.invalid);
    signOut.complete();
    await cancel;
    expect(recovery.phase, RecoveryPhase.idle);
  });

  test('Google callback accepts the authorization code on its own path', () {
    final googleCallback = Uri.parse('$googleAuthRedirect?code=test-code');
    expect(isGoogleSignInLink(googleCallback), isTrue);
    expect(hasGoogleSignInCode(googleCallback), isTrue);
    expect(isGoogleSignInLink(callback), isFalse);
    expect(
      hasGoogleSignInCode(Uri.parse('$googleAuthRedirect?error=access_denied')),
      isFalse,
    );
    expect(
      hasGoogleSignInCode(Uri.parse('$googleAuthRedirect#access_token=sample')),
      isFalse,
    );
  });

  test('Google sign-in uses the same check for a password recovery code',
      () async {
    final googleCallback = Uri.parse('$googleAuthRedirect?code=test-code');
    await recovery.handleLink(
      googleCallback,
      (_) async => AuthSessionUrlResponse(
        session: session,
        redirectType: AuthChangeEvent.passwordRecovery.name,
      ),
    );
    expect(recovery.phase, RecoveryPhase.required);
  });

  test('a regular email confirmation leaves normal sign-in available',
      () async {
    await recovery.handleLink(
      callback,
      (_) async => AuthSessionUrlResponse(session: session, redirectType: null),
    );
    expect(recovery.phase, RecoveryPhase.idle);
  });
}
