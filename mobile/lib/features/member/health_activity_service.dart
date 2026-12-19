import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HealthActivitySummary {
  const HealthActivitySummary({
    required this.steps,
    required this.measuredAt,
  });

  final int? steps;
  final DateTime measuredAt;
}

class HealthActivityService {
  HealthActivityService._();

  static final HealthActivityService instance = HealthActivityService._();
  late final Health _health = Health();

  bool get isSupported => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
  bool get isAppleHealth => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  String _setupKey(String accountId) => 'healthkit_setup_$accountId';

  static const _types = <HealthDataType>[
    HealthDataType.STEPS,
  ];

  Future<void> configure() => _health.configure();

  /// Android grants survive app restarts; never prompt just to inspect them.
  Future<bool?> hasReadAccess({required String accountId}) async {
    if (!isSupported) return false;
    if (isAppleHealth) {
      // Apple hides read authorization. Restore the fact that setup was
      // completed for this account, not an assertion of granted access.
      return (await SharedPreferences.getInstance()).getBool(_setupKey(accountId)) == true ? null : false;
    }
    await configure();
    if (await _health.getHealthConnectSdkStatus() != HealthConnectSdkStatus.sdkAvailable) return false;
    return (await _grantedReadTypes()).contains(HealthDataType.STEPS);
  }

  Future<List<HealthDataType>> _grantedReadTypes() async {
    if (isAppleHealth) {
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

  Future<bool> requestReadAccess({required String accountId}) async {
    if (!isSupported) return false;
    await configure();
    if (!isAppleHealth) {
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
    if (isAppleHealth) {
      if (authorized) await (await SharedPreferences.getInstance()).setBool(_setupKey(accountId), true);
      return authorized;
    }
    return (await _grantedReadTypes()).contains(HealthDataType.STEPS);
  }

  Future<HealthActivitySummary> readToday() async {
    if (!isSupported) throw UnsupportedError('Health data is unavailable on this device');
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
        ? await _health.getTotalStepsInInterval(start, end)
        : null;

    return HealthActivitySummary(steps: steps, measuredAt: now);
  }
}
