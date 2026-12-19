import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

@pragma('vm:entry-point')
Future<void> pushBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp();
    // Notification payloads are displayed by the operating system.
    // Do not display a second notification or access another user's data.
  } catch (error) {
    debugPrint('Background push initialization failed: ${error.runtimeType}');
  }
}
