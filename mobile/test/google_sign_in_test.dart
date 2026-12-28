import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/theme/app_theme.dart';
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
  testWidgets(
      'scrolls on a narrow screen with larger text and reveals password',
      (tester) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        theme: AppTheme.warm,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: const AuthScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Hoş geldin'), findsOneWidget);
    final password = find.byType(EditableText).last;
    expect(tester.widget<EditableText>(password).obscureText, isTrue);

    final showPassword = find.byTooltip('Şifreyi göster');
    await tester.scrollUntilVisible(showPassword.hitTestable(), 100,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(showPassword);
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(password).obscureText, isFalse);

    final register = find.textContaining('Hesabın yok mu?', findRichText: true);
    await tester.scrollUntilVisible(register.hitTestable(), 100,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(register);
    await tester.pumpAndSettle();
    expect(find.text('Üye kaydı'), findsOneWidget);
    expect(tester.widget<EditableText>(password).obscureText, isTrue);
    expect(tester.takeException(), isNull);
  });
}
