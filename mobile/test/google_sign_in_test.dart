import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/auth/auth_providers.dart';
import 'package:gym_app/features/auth/auth_repository.dart';
import 'package:gym_app/features/auth/auth_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _DisabledGoogleAuth extends Fake implements AuthRepository {
  var attempts = 0;

  @override
  Future<void> signInWithGoogle() async {
    attempts++;
    throw const AuthException('Provider disabled', code: 'provider_disabled');
  }
}

void main() {
  testWidgets('Google sign-in can start without filling the password form',
      (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final auth = _DisabledGoogleAuth();
    await tester.pumpWidget(ProviderScope(
      overrides: [authRepositoryProvider.overrideWithValue(auth)],
      child: const MaterialApp(home: AuthScreen()),
    ));

    final google = find.text('Google ile devam et');
    await tester.scrollUntilVisible(google.hitTestable(), 120,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(google);
    await tester.pumpAndSettle();

    expect(auth.attempts, 1);
    expect(find.text('Geçerli e-posta gir.'), findsNothing);
    expect(
      find.text('Google ile giriş bu salon için henüz etkinleştirilmedi.'),
      findsOneWidget,
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
