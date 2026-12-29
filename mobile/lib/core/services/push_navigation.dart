import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../features/member/member_notifications_screen.dart';
import '../widgets/app_motion.dart';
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
    FirebaseMessaging.onMessage
        .listen((message) => unawaited(_showInApp(client, message)));
    FirebaseMessaging.onMessageOpenedApp
        .listen((message) => unawaited(_open(client, message)));
    unawaited(_initial(client));
  }

  static Future<void> _showInApp(
      SupabaseClient client, RemoteMessage message) async {
    final uid = client.auth.currentUser?.id;
    final notificationId = message.data['notification_id'];
    if (uid == null || notificationId is! String || notificationId.isEmpty)
      return;
    final id = message.messageId ?? notificationId;
    if (!_seen.add('$uid:$id')) return;
    if (_seen.length > 200) _seen.remove(_seen.first);

    try {
      final row = await client
          .from('notification_outbox')
          .select('title,body')
          .eq('recipient_id', uid)
          .eq('id', notificationId)
          .maybeSingle();
      if (row == null || client.auth.currentUser?.id != uid) return;
      final title = row['title']?.toString().trim() ?? '';
      final body = row['body']?.toString().trim() ?? '';
      if (title.isEmpty && body.isEmpty) return;
      final banner = messenger.currentState;
      if (banner == null) return;
      banner.showSnackBar(
          SnackBar(
            content: Text(
              [if (title.isNotEmpty) title, if (body.isNotEmpty) body]
                  .join('\n'),
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
            ),
            action: SnackBarAction(
              label: 'Aç',
              onPressed: () {
                if (client.auth.currentUser?.id == uid) {
                  unawaited(_open(client, message));
                }
              },
            ),
          ),
          snackBarAnimationStyle: AnimationStyle(
            duration: motionDuration(banner.context, 220),
            reverseDuration: motionDuration(banner.context, 160),
          ));
    } catch (_) {
      // The device notification is still listed in the inbox.
    }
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
      if (id is String) {
        try {
          final row = await client.from('notification_outbox')
              .select('event_type').eq('id', id).eq('recipient_id', uid).maybeSingle();
          if (row?['event_type'] == 'pt_message' && nav.mounted &&
              client.auth.currentUser?.id == uid &&
              await openPtMessageNotification(nav, client, id)) {
            return;
          }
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
