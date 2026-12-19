import 'package:flutter/foundation.dart';

/// Public client configuration only. Missing or unsupported platform values
/// keep device registration unavailable instead of borrowing another app's ID.
class PushClientConfiguration {
  const PushClientConfiguration._({
    required this.platform,
    required this.apiKey,
    required this.appId,
    required this.senderId,
    required this.projectId,
    this.iosBundleId,
  });

  final String platform;
  final String apiKey;
  final String appId;
  final String senderId;
  final String projectId;
  final String? iosBundleId;

  static PushClientConfiguration? resolve({
    required TargetPlatform target,
    required bool isWeb,
    required String androidApiKey,
    required String androidAppId,
    required String iosApiKey,
    required String iosAppId,
    required String iosBundleId,
    required String senderId,
    required String projectId,
  }) {
    if (isWeb || senderId.isEmpty || projectId.isEmpty) return null;
    switch (target) {
      case TargetPlatform.android:
        if (androidApiKey.isEmpty || androidAppId.isEmpty) return null;
        return PushClientConfiguration._(
          platform: 'android', apiKey: androidApiKey, appId: androidAppId,
          senderId: senderId, projectId: projectId,
        );
      case TargetPlatform.iOS:
        if (iosApiKey.isEmpty || iosAppId.isEmpty || iosBundleId.isEmpty) {
          return null;
        }
        return PushClientConfiguration._(
          platform: 'ios', apiKey: iosApiKey, appId: iosAppId,
          senderId: senderId, projectId: projectId, iosBundleId: iosBundleId,
        );
      default:
        return null;
    }
  }

  static PushClientConfiguration? get current => resolve(
    target: defaultTargetPlatform,
    isWeb: kIsWeb,
    androidApiKey: const String.fromEnvironment('FCM_API_KEY'),
    androidAppId: const String.fromEnvironment('FCM_APP_ID'),
    iosApiKey: const String.fromEnvironment('FCM_IOS_API_KEY'),
    iosAppId: const String.fromEnvironment('FCM_IOS_APP_ID'),
    iosBundleId: const String.fromEnvironment('FCM_IOS_BUNDLE_ID'),
    senderId: const String.fromEnvironment('FCM_SENDER_ID'),
    projectId: const String.fromEnvironment('FCM_PROJECT_ID'),
  );
}
