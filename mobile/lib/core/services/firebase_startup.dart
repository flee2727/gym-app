import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

class FirebaseStartup {
  FirebaseStartup._();

  static bool get isReady => Firebase.apps.isNotEmpty;

  static Future<bool> initialize() async {
    if (kIsWeb || (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS)) return false;
    try {
      if (!isReady) await Firebase.initializeApp();
      return true;
    } catch (error) {
      debugPrint('Firebase initialization failed: ${error.runtimeType}');
      return false;
    }
  }

  static Future<AuthorizationStatus?> requestNotificationPermission() async {
    if (!isReady) return null;
    try {
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      return settings.authorizationStatus;
    } catch (error) {
      debugPrint('Notification permission failed: ${error.runtimeType}');
      return null;
    }
  }
}
