import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_app/features/member/health_activity_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('permission selection is per account and stopped selection stays empty', () async {
    SharedPreferences.setMockInitialValues({
      'health_read_selection_v2_a': ['pulse', 'sleep'],
      'health_read_selection_v2_b': <String>[],
      'health_extra_read_legacy': true,
    });
    final service = HealthActivityService.instance;
    expect(await service.selectedReadings(accountId: 'a'), {ActivityReading.pulse, ActivityReading.sleep});
    expect(await service.selectedReadings(accountId: 'b'), isEmpty);
    expect(await service.selectedReadings(accountId: 'c'), isEmpty);
    await service.disconnect(accountId:'a');
    expect(await service.selectedReadings(accountId:'a'),isEmpty);
    expect(await service.selectedReadings(accountId: 'legacy'),
      {ActivityReading.steps, ActivityReading.distance, ActivityReading.restingPulse});
  });

  test('desktop skips mobile health plugins', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final service = HealthActivityService.instance;
    expect(service.isSupported, false);
    expect(await service.hasReadAccess(accountId: 'fake-test'), false);
    expect(await service.requestReadAccess(accountId: 'fake-test'), false);
  });
}
