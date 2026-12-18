import 'dart:io';

import 'package:health/health.dart';
import 'package:permission_handler/permission_handler.dart';

class HealthActivitySummary {
  const HealthActivitySummary({
    required this.steps,
  });

  final int steps;
}

class HealthActivityService {
  HealthActivityService._();

  static final HealthActivityService instance = HealthActivityService._();
  final Health _health = Health();

  static const _types = <HealthDataType>[
    HealthDataType.STEPS,
  ];

  Future<void> configure() => _health.configure();

  /// Android grants survive app restarts; never prompt just to inspect them.
  Future<bool?> hasReadAccess() async {
    await configure();
    if (!Platform.isAndroid) return null;
    if (await _health.getHealthConnectSdkStatus() != HealthConnectSdkStatus.sdkAvailable) return false;
    return (await _grantedReadTypes()).contains(HealthDataType.STEPS);
  }

  Future<List<HealthDataType>> _grantedReadTypes() async {
    if (Platform.isIOS) {
      // HealthKit intentionally does not disclose read authorization state.
      return _types;
    }

    final granted = <HealthDataType>[];
    for (final type in _types) {
      if (await _health.hasPermissions([type]) == true) {
        granted.add(type);
      }
    }
    return granted;
  }

  Future<bool> requestReadAccess() async {
    await configure();
    if (Platform.isAndroid) {
      final sdkStatus = await _health.getHealthConnectSdkStatus();
      if (sdkStatus == HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired) {
        await _health.installHealthConnect();
        throw StateError('Health Connect yükleme veya güncelleme işlemini tamamlayıp tekrar bağlan.');
      }
      if (sdkStatus != HealthConnectSdkStatus.sdkAvailable) {
        throw StateError('Bu cihazda Health Connect kullanılamıyor.');
      }

      // Health Connect read access is separate from device sensor access.
      if ((await _grantedReadTypes()).contains(HealthDataType.STEPS)) return true;
      await Permission.activityRecognition.request();
    }

    // The plugin can return false when the permission sheet is already open or
    // cannot be displayed. Verify the actual per-type grants afterwards so
    // previously granted permissions are not incorrectly reported as failed.
    final authorized = await _health.requestAuthorization(_types,
      permissions: [HealthDataAccess.READ]);
    return Platform.isIOS ? authorized : (await _grantedReadTypes()).contains(HealthDataType.STEPS);
  }

  Future<HealthActivitySummary> readToday() async {
    await configure();
    final grantedTypes = await _grantedReadTypes();
    if (grantedTypes.isEmpty) {
      throw StateError('Health Connect için gerekli okuma izinleri bulunamadı. Uygulama izinlerini kontrol et.');
    }

    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = now;

    final hasSteps = grantedTypes.contains(HealthDataType.STEPS);
    final steps = hasSteps
        ? (await _health.getTotalStepsInInterval(start, end)) ?? 0
        : 0;

    return HealthActivitySummary(steps: steps);
  }
}
