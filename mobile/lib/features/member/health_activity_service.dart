import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HealthActivitySummary {
  const HealthActivitySummary({
    required this.steps,
    required this.measuredAt,
    this.distanceMeters,
    this.restingHeartRate,
    this.extraEnabled = false,
  });

  final int? steps;
  final DateTime measuredAt;
  final double? distanceMeters;
  final double? restingHeartRate;
  final bool extraEnabled;
}

class HealthActivityService {
  HealthActivityService._();

  static final HealthActivityService instance = HealthActivityService._();
  late final Health _health = Health();

  bool get isSupported => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
  bool get isAppleHealth => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  String _setupKey(String accountId) => 'healthkit_setup_$accountId';

  String _extraKey(String accountId) => 'health_extra_read_$accountId';
  HealthDataType get _distanceType => isAppleHealth
      ? HealthDataType.DISTANCE_WALKING_RUNNING
      : HealthDataType.DISTANCE_DELTA;
  List<HealthDataType> get _extraTypes => [
    _distanceType, HealthDataType.RESTING_HEART_RATE,
  ];

  Future<bool> requestExtraAccess({required String accountId}) async {
    if (!isSupported) return false;
    await configure();
    final types = _extraTypes;
    final granted = await _health.requestAuthorization(types,
        permissions: List.filled(types.length, HealthDataAccess.READ));
    // Android allows partial permissions. Apple does not expose read grants.
    bool accepted = granted;
    if (!isAppleHealth) {
      accepted = false;
      for (final type in types) {
        if (await _health.hasPermissions([type]) == true) accepted = true;
      }
    }
    await (await SharedPreferences.getInstance()).setBool(_extraKey(accountId), accepted);
    return accepted;
  }

  Future<bool> extraReadEnabled({required String accountId}) async =>
      (await SharedPreferences.getInstance()).getBool(_extraKey(accountId)) == true;

  Future<void> disableExtraAccess({required String accountId}) async {
    await (await SharedPreferences.getInstance()).remove(_extraKey(accountId));
  }

  Future<double?> _latestValue(HealthDataType type, DateTime start, DateTime end) async {
    try {
      if (!isAppleHealth && await _health.hasPermissions([type]) != true) return null;
      final readings = (await _health.getHealthDataFromTypes(
        types: [type], startTime: start, endTime: end,
      )).toList();
      readings.sort((a, b) => b.dateTo.compareTo(a.dateTo));
      for (final reading in readings) {
        final value = reading.value;
        if (value is NumericHealthValue) {
          final number = value.numericValue.toDouble();
          if (number.isFinite && number >= 0) return number;
        }
      }
    } catch (_) {
      // An optional type may be unavailable or its permission may be revoked.
      // Keep the existing step connection usable.
    }
    return null;
  }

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

  Future<HealthActivitySummary> readToday({required String accountId}) async {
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

    final extraEnabled = await extraReadEnabled(accountId: accountId);
    final additional = extraEnabled
        ? await Future.wait([
            _latestValue(_distanceType, start, end),
            _latestValue(HealthDataType.RESTING_HEART_RATE, start, end),
          ])
        : <double?>[null, null];
    return HealthActivitySummary(steps: steps, measuredAt: now,
        extraEnabled: extraEnabled, distanceMeters: additional[0],
        restingHeartRate: additional[1]);
  }
}
