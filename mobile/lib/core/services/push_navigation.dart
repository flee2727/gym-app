import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/member/member_notifications_screen.dart';
import 'notification_prompt.dart';
import 'push_click_router.dart';

class PushNavigation {
  static final navigator = GlobalKey<NavigatorState>();
  static final messenger = GlobalKey<ScaffoldMessengerState>();
  static final _router = PushClickRouter();
  static NotificationPromptController? _prompts;
  static DateTime _startedAt = DateTime.now();
  static bool _started = false;
  static bool _opening = false;

  static void start(SupabaseClient client) {
    if (_started) return;
    _started = true;
    _startedAt = DateTime.now();
    _prompts = NotificationPromptController(
      readState: (notificationId) => _readState(client, notificationId),
    );
    FirebaseMessaging.onMessage.listen((message) {
      unawaited(_showForeground(client, message));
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

  static Future<void> _showForeground(
      SupabaseClient client, RemoteMessage message) async {
    if (client.auth.currentUser == null) return;
    final prompts = _prompts;
    if (prompts == null) return;
    final notificationId = validNotificationId(message.data['notification_id']);
    final show = await prompts.maybeShow(
      notificationId: notificationId,
      messageId: message.messageId,
      sentAt: message.sentTime,
      sessionStartedAt: _startedAt,
    );
    if (!show || client.auth.currentUser == null) return;
    final state = messenger.currentState;
    if (state == null) return;
    state.showSnackBar(SnackBar(
      content: const Text('Yeni bildirimin var.'),
      duration: const Duration(seconds: 4),
      action: SnackBarAction(
        label: 'Aç',
        onPressed: () => _open(
          client,
          PushNavigationIntent(notificationId: notificationId),
        ),
      ),
    ));
  }

  static Future<NotificationReadState> _readState(
    SupabaseClient client,
    String notificationId,
  ) async {
    try {
      final row = await client
          .from('notification_outbox')
          .select('read_at')
          .eq('id', notificationId)
          .maybeSingle();
      if (row == null) return NotificationReadState.missing;
      return row['read_at'] == null
          ? NotificationReadState.unread
          : NotificationReadState.read;
    } catch (_) {
      // A transient read-state failure must not block a new notification.
      return NotificationReadState.unknown;
    }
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
