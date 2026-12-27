import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../features/member/member_notifications_screen.dart';
import '../../features/member/pt_messaging_screen.dart';

class PushNavigation {
  static final navigator = GlobalKey<NavigatorState>();
  static final messenger = GlobalKey<ScaffoldMessengerState>();
  static bool _started = false;
  static bool _opening = false;
  static final Set<String> _seen = {};

  static void start(SupabaseClient client) {
    if (_started) return;
    _started = true;
    FirebaseMessaging.onMessage.listen((message) {
      final uid = client.auth.currentUser?.id;
      if (uid == null) return;
      final id = message.messageId;
      if (id != null && !_seen.add(id)) return;
      if (_seen.length > 200) _seen.remove(_seen.first);
      messenger.currentState?.showSnackBar(SnackBar(
        content: const Text('Yeni bildirimin var.'),
        action: SnackBarAction(
            label: 'Aç',
            onPressed: () {
              if (client.auth.currentUser?.id == uid)
                unawaited(_open(client, message));
            }),
      ));
    });
    FirebaseMessaging.onMessageOpenedApp
        .listen((message) => unawaited(_open(client, message)));
    unawaited(_initial(client));
  }

  static Future<void> _initial(SupabaseClient client) async {
    try {
      final message = await FirebaseMessaging.instance.getInitialMessage();
      if (message != null) await _open(client, message);
    } catch (_) {
      // App remains usable if initial notification cannot be read.
    }
  }

  static Future<void> _open(
      SupabaseClient client, RemoteMessage message) async {
    final nav = navigator.currentState;
    final uid = client.auth.currentUser?.id;
    if (nav == null || uid == null || _opening) return;
    _opening = true;
    try {
      final id = message.data['notification_id'];
      if (message.data['event_type'] == 'pt_message' && id is String) {
        try {
          if (await openPtMessageNotification(nav, client, id)) return;
        } catch (_) {
          // The inbox remains useful when a conversation cannot be resolved.
        }
      }
      if (nav.mounted && client.auth.currentUser?.id == uid) {
        await nav.push<void>(MaterialPageRoute<void>(
          builder: (_) => const NotificationInboxScreen(),
        ));
      }
    } finally {
      _opening = false;
    }
  }
}
