import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/notifications/push_configuration.dart';

PushClientConfiguration? config(TargetPlatform platform, {
  bool web = false, String iosKey = 'ios-api', String iosId = 'ios-app',
  String bundle = 'com.h2hfitness.h2hfitness', String androidId = 'android-app',
  String sender = 'sender', String project = 'project',
}) => PushClientConfiguration.resolve(
  target: platform, isWeb: web, androidApiKey: 'android-api',
  androidAppId: androidId, iosApiKey: iosKey, iosAppId: iosId,
  iosBundleId: bundle, senderId: sender, projectId: project,
);

void main() {
  test('Android retains its own Firebase application configuration', () {
    final c = config(TargetPlatform.android, iosKey: '', iosId: '', bundle: '')!;
    expect(c.platform, 'android');
    expect(c.appId, 'android-app');
    expect(c.iosBundleId, isNull);
  });
  test('iOS uses separate public application values', () {
    final c = config(TargetPlatform.iOS, androidId: '')!;
    expect(c.platform, 'ios');
    expect(c.apiKey, 'ios-api');
    expect(c.appId, 'ios-app');
    expect(c.iosBundleId, 'com.h2hfitness.h2hfitness');
  });
  test('partial iOS or shared configuration disables registration', () {
    expect(config(TargetPlatform.iOS, iosKey: ''), isNull);
    expect(config(TargetPlatform.iOS, iosId: ''), isNull);
    expect(config(TargetPlatform.iOS, bundle: ''), isNull);
    expect(config(TargetPlatform.iOS, sender: ''), isNull);
    expect(config(TargetPlatform.android, project: ''), isNull);
  });
  test('web and non-mobile platforms cannot register device tokens', () {
    expect(config(TargetPlatform.iOS, web: true), isNull);
    expect(config(TargetPlatform.macOS), isNull);
    expect(config(TargetPlatform.windows), isNull);
  });
}
