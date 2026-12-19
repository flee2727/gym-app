import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../features/member/member_notifications_screen.dart';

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
        action: SnackBarAction(label: 'Aç', onPressed: () {
          if (client.auth.currentUser?.id == uid) _open(client);
        }),
      ));
    });
    FirebaseMessaging.onMessageOpenedApp.listen((_) => _open(client));
    unawaited(_initial(client));
  }

  static Future<void> _initial(SupabaseClient client) async {
    try {
      if (await FirebaseMessaging.instance.getInitialMessage() != null) {
        _open(client);
      }
    } catch (_) {
      // App remains usable if initial notification cannot be read.
    }
  }

  static void _open(SupabaseClient client) {
    final nav = navigator.currentState;
    if (nav == null || client.auth.currentUser == null || _opening) return;
    _opening = true;
    unawaited(nav.push<void>(MaterialPageRoute<void>(
      builder: (_) => const NotificationInboxScreen(),
    )).whenComplete(() { _opening = false; }));
  }
}
