import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/member/health_activity_service.dart';

void main() {
  test('desktop skips mobile health plugins', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final service = HealthActivityService.instance;
    expect(service.isSupported, false);
    expect(await service.hasReadAccess(accountId: 'fake-test'), false);
    expect(await service.requestReadAccess(accountId: 'fake-test'), false);
  });
}
