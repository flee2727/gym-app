import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_messaging_platform_interface/firebase_messaging_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/services/push_navigation.dart';
import 'package:gym_app/core/theme/app_theme.dart';
import 'package:gym_app/core/widgets/startup_destination.dart';
import 'package:gym_app/features/member/announcement_prompt.dart';
import 'package:gym_app/features/member/member_profile_screen.dart';
// Supabase's test transport uses its existing HTTP dependency.
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  var acknowledged = false;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    final expiry = DateTime.now().add(const Duration(hours: 1));
    final claims = base64Url
        .encode(utf8.encode(jsonEncode({
          'exp': expiry.millisecondsSinceEpoch ~/ 1000,
        })))
        .replaceAll('=', '');
    await Supabase.initialize(
      url: 'https://fixture.example',
      publishableKey: 'fixture-key',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
      ),
      httpClient: MockClient((request) async {
        if (request.url.pathSegments.last == 'announcement_reads' &&
            request.method == 'POST') {
          acknowledged = true;
          return http.Response('', 201, request: request);
        }
        final Object? body = switch (request.url.pathSegments.last) {
          'token' => {
              'access_token': 'eyJhbGciOiJIUzI1NiJ9.$claims.fixture',
              'refresh_token': 'fixture',
              'token_type': 'bearer',
              'expires_in': 3600,
              'user': {
                'id': 'fixture-member',
                'app_metadata': {},
                'user_metadata': {},
                'aud': 'authenticated',
                'created_at': '2026-01-01T00:00:00Z'
              },
            },
          'profiles' => {
              'full_name': 'Deneme Danışanı',
              'phone': '05000000000'
            },
          'memberships' => [
              {
                'starts_at': '2025-01-01T00:00:00Z',
                'ends_at': expiry.toIso8601String(),
                'status': 'active',
                'membership_packages': {'name': 'Salon üyeliği'}
              },
            ],
          'freeze_requests' => [
              {
                'starts_on': '2026-01-05',
                'ends_on': '2026-01-12',
                'status': 'rejected'
              },
            ],
          'announcements' => [
              {
                'id': 'fixture-announcement',
                'title': 'Salon duyurusu',
                'body': 'Haftalık çalışma saatleri',
              },
            ],
          'announcement_reads' => [
              if (acknowledged) {'announcement_id': 'fixture-announcement'},
            ],
          'notification_outbox' => [
              if (request.url.queryParameters['id'] ==
                      'eq.fixture-notification' &&
                  request.url.queryParameters['recipient_id'] ==
                      'eq.fixture-member')
                {
                  'title': 'Salon saatleri',
                  'body': 'Pazar günü saat 10.00’da açılıyoruz.'
                },
            ],
          'gym_settings' => [
              {'gym_name': 'Deneme Salonu', 'contact_phone': null},
            ],
          _ => throw StateError('Beklenmeyen test isteği: ${request.url.path}'),
        };
        return http.Response(jsonEncode(body), 200,
            request: request,
            headers: {'content-type': 'application/json; charset=utf-8'});
      }),
    );
    await Supabase.instance.client.auth.signInWithPassword(
      email: 'fixture@example.test',
      password: 'fixture-password',
    );
  });

  tearDownAll(() async => Supabase.instance.dispose());

  for (final width in [320.0, 360.0]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('üye profili $width genişlikte ve $scale ölçekte',
          (tester) async {
        tester.view.physicalSize = Size(width, 780);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(MaterialApp(
          theme: AppTheme.dark,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: const MemberProfileScreen(),
        ));
        await tester.pumpAndSettle();
        expect(find.text('H2H FITNESS ÜYESİ'), findsOneWidget);
        final list = find.byType(Scrollable).first;
        for (final title in [
          'Profili kaydet',
          'AI veri aktarım izni',
          'Salon üyeliği',
          'Reddedildi',
          'Gizlilik ve Açık Rıza',
          'Salon duyurusu',
          'Salon iletişim bilgileri',
        ]) {
          await tester.scrollUntilVisible(find.text(title).hitTestable(), 180,
              scrollable: list);
          expect(find.text(title).hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
        expect(find.text('Personel başvurusu'), findsNothing);
      });
    }
  }
  testWidgets('unread announcement opens after startup and is remembered',
      (tester) async {
    const memberHome = MaterialApp(
      home: StartupDestination(child: Scaffold(body: AnnouncementPrompt())),
    );
    await tester.pumpWidget(const StartupPresentation(app: memberHome));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(AlertDialog), findsNothing);

    await tester.pumpAndSettle();
    expect(find.text('Salon duyurusu'), findsOneWidget);
    expect(find.text('Haftalık çalışma saatleri'), findsOneWidget);
    expect(acknowledged, isFalse);
    await tester.tap(find.text('Tamam'));
    await tester.pumpAndSettle();
    expect(acknowledged, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(memberHome);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });
  testWidgets('foreground notification shows its authorized title and body',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      scaffoldMessengerKey: PushNavigation.messenger,
      home: const Scaffold(body: Text('Üye ana ekranı')),
    ));
    PushNavigation.start(Supabase.instance.client);
    FirebaseMessagingPlatform.onMessage.add(const RemoteMessage(
      messageId: 'test-push',
      data: {'notification_id': 'fixture-notification'},
    ));
    await tester.pumpAndSettle();
    expect(find.text('Salon saatleri\nPazar günü saat 10.00’da açılıyoruz.'),
        findsOneWidget);
    expect(find.text('Yeni bildirimin var.'), findsNothing);

    FirebaseMessagingPlatform.onMessage.add(const RemoteMessage(
      messageId: 'test-other-push',
      data: {'notification_id': 'unavailable-notification'},
      notification: RemoteNotification(title: 'Görüntülenmemesi gereken metin'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Görüntülenmemesi gereken metin'), findsNothing);
  });
}
