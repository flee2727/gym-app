import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/member/pt_messaging_screen.dart';
// Supabase's transport dependencies are reused for the test fixture.
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
// ignore: depend_on_referenced_packages
import 'package:web_socket_channel/web_socket_channel.dart';

class _SilentSocket extends Fake implements WebSocketChannel {
  @override
  final Future<void> ready = Completer<void>().future;

  @override
  final WebSocketSink sink = _SilentSink();

  @override
  final Stream<dynamic> stream = StreamController<dynamic>().stream;
}

class _SilentSink extends Fake implements WebSocketSink {
  @override
  void add(dynamic data) {}

  @override
  Future<void> close([int? closeCode, String? closeReason]) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Completer<void> receipt;
  var readCalls = 0;
  var unread = true;
  var sentReply = false;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    final expiry = DateTime.now().add(const Duration(hours: 1));
    final claims = base64Url
        .encode(utf8.encode(jsonEncode({
          'exp': expiry.millisecondsSinceEpoch ~/ 1000,
        })))
        .replaceAll('=', '');
    final sentAt = DateTime.now().toUtc().toIso8601String();
    await Supabase.initialize(
      url: 'https://fixture.example',
      publishableKey: 'fixture-key',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
      ),
      realtimeClientOptions: RealtimeClientOptions(
        transport: (_, __) => _SilentSocket(),
        timeout: const Duration(milliseconds: 100),
        disconnectOnEmptyChannelsAfter: Duration.zero,
      ),
      httpClient: MockClient((request) async {
        final path = request.url.pathSegments.last;
        if (path == 'mark_pt_member_messages_read') {
          readCalls++;
          await receipt.future;
          unread = false;
        }
        if (path == 'send_pt_chat_once') sentReply = true;
        final Object? body = switch (path) {
          'token' => {
              'access_token': 'eyJhbGciOiJIUzI1NiJ9.$claims.fixture',
              'refresh_token': 'fixture',
              'token_type': 'bearer',
              'expires_in': 3600,
              'user': {
                'id': 'trainer',
                'app_metadata': {},
                'user_metadata': {},
                'aud': 'authenticated',
                'created_at': sentAt,
              },
            },
          'get_pt_chat_inbox' => [
              {
                'pt_id': 'trainer',
                'member_id': 'member',
                'peer_name': 'Danışan',
                'last_message': sentReply ? 'Yanıt' : 'Merhaba',
                'last_message_at': sentAt,
                'unread_count': unread ? 1 : 0
              },
            ],
          'pt_chat_is_available' => true,
          'pt_member_messages' => [
              {
                'id': 'first',
                'sender_id': 'member',
                'message': 'Merhaba',
                'created_at': sentAt,
                'read_at': unread ? null : sentAt
              },
              if (sentReply)
                {
                  'id': 'reply',
                  'sender_id': 'trainer',
                  'message': 'Yanıt',
                  'created_at': sentAt,
                  'read_at': null
                },
            ],
          'mark_pt_member_messages_read' => 1,
          'send_pt_chat_once' => 'reply',
          _ => throw StateError('Unexpected test request: $path'),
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

  tearDownAll(() => Supabase.instance.dispose());

  testWidgets('inbox clears the unread badge when a delayed receipt completes',
      (tester) async {
    receipt = Completer<void>();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(const MaterialApp(home: PtMessagingScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(Badge), findsOneWidget);

    await tester.tap(find.text('Danışan'));
    await tester.pumpAndSettle();
    expect(find.text('Merhaba'), findsOneWidget);
    expect(readCalls, 1);
    await tester.enterText(find.byType(TextField), 'Yanıt');
    await tester.tap(find.byTooltip('Gönder'));
    await tester.pumpAndSettle();
    expect(sentReply, isTrue);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(Badge), findsOneWidget);
    expect(find.text('Yanıt'), findsOneWidget);

    receipt.complete();
    await tester.pumpAndSettle();
    expect(find.byType(Badge), findsNothing);
    expect(readCalls, 1);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 200));
    await Supabase.instance.client.realtime.disconnect();
  });
}
