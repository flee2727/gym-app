import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/theme/app_theme.dart';
import 'package:gym_app/features/auth/auth_screen.dart';

void main() {
  testWidgets('single sign-in remains usable on a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(child: MaterialApp(theme: AppTheme.dark, home: const AuthScreen())));
    await tester.pumpAndSettle();
    expect(find.text('Üye ve personel girişi'), findsOneWidget);
    expect(find.text('E-posta'), findsOneWidget);
    expect(find.text('Şifre'), findsOneWidget);
    await tester.ensureVisible(find.text('GİRİŞ YAP'));
    expect(find.text('GİRİŞ YAP'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Telefonla giriş'));
    await tester.tap(find.text('Telefonla giriş'));
    await tester.pumpAndSettle();
    expect(find.text('Telefon numarasıyla giriş'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
