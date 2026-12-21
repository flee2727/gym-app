import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/member/member_notifications_screen.dart';
import 'push_click_router.dart';

class PushNavigation {
  static final navigator = GlobalKey<NavigatorState>();
  static final messenger = GlobalKey<ScaffoldMessengerState>();
  static final _router = PushClickRouter();
  static bool _started = false;
  static bool _opening = false;

  static void start(SupabaseClient client) {
    if (_started) return;
    _started = true;
    FirebaseMessaging.onMessage.listen((message) {
      final intent = _router.route(
        messageId: message.messageId,
        data: message.data,
        signedIn: client.auth.currentUser != null,
      );
      if (intent == null) return;
      messenger.currentState?.showSnackBar(SnackBar(
        content: const Text('Yeni bildirimin var.'),
        action: SnackBarAction(
          label: 'Aç',
          onPressed: () => _open(client, intent),
        ),
      ));
    });
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      final intent = _router.route(
        messageId: message.messageId,
        data: message.data,
        signedIn: client.auth.currentUser != null,
      );
      if (intent != null) _open(client, intent);
    });
    unawaited(_initial(client));
  }

  static Future<void> _initial(SupabaseClient client) async {
    try {
      final message = await FirebaseMessaging.instance.getInitialMessage();
      if (message == null) return;
      final intent = _router.route(
        messageId: message.messageId,
        data: message.data,
        signedIn: client.auth.currentUser != null,
      );
      if (intent != null) _open(client, intent);
    } catch (_) {
      // App remains usable if the initial notification cannot be read.
    }
  }

  static void _open(SupabaseClient client, PushNavigationIntent intent) {
    final nav = navigator.currentState;
    if (nav == null || client.auth.currentUser == null || _opening) return;
    _opening = true;
    unawaited(nav
        .push<void>(MaterialPageRoute<void>(
      builder: (_) => NotificationInboxScreen(
        initialNotificationId: intent.notificationId,
      ),
    ))
        .whenComplete(() {
      _opening = false;
    }));
  }
}
