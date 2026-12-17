import 'dart:io';

import 'package:health/health.dart';
import 'package:permission_handler/permission_handler.dart';

class HealthActivitySummary {
  const HealthActivitySummary({
    required this.steps,
    required this.activeCalories,
    required this.walkingDistanceMeters,
  });

  final int steps;
  final double activeCalories;
  final double walkingDistanceMeters;
}

class HealthActivityService {
  HealthActivityService._();

  static final HealthActivityService instance = HealthActivityService._();
  final Health _health = Health();

  static const _types = <HealthDataType>[
    HealthDataType.STEPS,
    HealthDataType.ACTIVE_ENERGY_BURNED,
    HealthDataType.DISTANCE_WALKING_RUNNING,
  ];

  Future<void> configure() => _health.configure();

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
        return false;
      }
      if (sdkStatus != HealthConnectSdkStatus.sdkAvailable) {
        throw StateError('Bu cihazda Health Connect kullanılamıyor.');
      }

      final activityPermission = await Permission.activityRecognition.request();
      if (!activityPermission.isGranted) {
        throw StateError('Adım verileri için fiziksel aktivite izni gerekli.');
      }
    }

    // The plugin can return false when the permission sheet is already open or
    // cannot be displayed. Verify the actual per-type grants afterwards so
    // previously granted permissions are not incorrectly reported as failed.
    await _health.requestAuthorization(_types);
    return (await _grantedReadTypes()).isNotEmpty;
  }

  Future<HealthActivitySummary> readToday() async {
    await configure();
    final grantedTypes = await _grantedReadTypes();
    if (grantedTypes.isEmpty) {
      throw StateError('Health Connect için gerekli okuma izinleri bulunamadı. Uygulama izinlerini kontrol et.');
    }

    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = start.add(const Duration(days: 1));

    final hasSteps = grantedTypes.contains(HealthDataType.STEPS);
    final steps = hasSteps
        ? (await _health.getTotalStepsInInterval(start, end)) ?? 0
        : 0;

    final readableMetricTypes = grantedTypes
        .where((type) => type != HealthDataType.STEPS)
        .toList();
    final points = readableMetricTypes.isEmpty
        ? <HealthDataPoint>[]
        : await _health.getHealthDataFromTypes(
            types: readableMetricTypes,
            startTime: start,
            endTime: end,
          );

    double sumFor(HealthDataType type) {
      return points
          .where((point) => point.type == type)
          .fold<double>(0, (sum, point) {
        final value = point.value;
        if (value is NumericHealthValue) return sum + value.numericValue;
        return sum;
      });
    }

    return HealthActivitySummary(
      steps: steps,
      activeCalories: sumFor(HealthDataType.ACTIVE_ENERGY_BURNED),
      walkingDistanceMeters: sumFor(HealthDataType.DISTANCE_WALKING_RUNNING),
    );
  }
}
