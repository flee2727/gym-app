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
    return _health.requestAuthorization(_types);
  }

  Future<HealthActivitySummary> readToday() async {
    await configure();
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = start.add(const Duration(days: 1));

    final steps = (await _health.getTotalStepsInInterval(start, end)) ?? 0;

    final points = await _health.getHealthDataFromTypes(
      types: _types.where((type) => type != HealthDataType.STEPS).toList(),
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
