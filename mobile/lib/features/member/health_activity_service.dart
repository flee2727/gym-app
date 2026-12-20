import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ActivityReading {
  steps('Adım'), distance('Mesafe'), restingPulse('Dinlenik nabız'),
  pulse('Son nabız'), sleep('Uyku kaydı'), workout('Antrenman kaydı');
  const ActivityReading(this.label);
  final String label;
}

class HealthActivitySummary {
  const HealthActivitySummary({required this.steps, required this.measuredAt,
    this.distanceMeters, this.restingHeartRate, this.heartRate,
    this.sleepMinutes, this.workoutAt, this.extraEnabled = false});
  final int? steps;
  final DateTime measuredAt;
  final double? distanceMeters, restingHeartRate, heartRate;
  final int? sleepMinutes;
  final DateTime? workoutAt;
  final bool extraEnabled;
}

class HealthActivityService {
  HealthActivityService._();
  static final HealthActivityService instance = HealthActivityService._();
  late final Health _health = Health();

  bool get isSupported => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
  bool get isAppleHealth => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  String _setupKey(String id) => 'healthkit_setup_$id';
  String _selectionKey(String id) => 'health_read_selection_v2_$id';
  String _extraKey(String id) => 'health_extra_read_$id';
  HealthDataType _type(ActivityReading reading) => switch (reading) {
    ActivityReading.steps => HealthDataType.STEPS,
    ActivityReading.distance => isAppleHealth ? HealthDataType.DISTANCE_WALKING_RUNNING : HealthDataType.DISTANCE_DELTA,
    ActivityReading.restingPulse => HealthDataType.RESTING_HEART_RATE,
    ActivityReading.pulse => HealthDataType.HEART_RATE,
    ActivityReading.sleep => isAppleHealth ? HealthDataType.SLEEP_ASLEEP : HealthDataType.SLEEP_SESSION,
    ActivityReading.workout => HealthDataType.WORKOUT,
  };

  Future<Set<ActivityReading>> selectedReadings({required String accountId}) async {
    final prefs = await SharedPreferences.getInstance();
    final selection = prefs.getStringList(_selectionKey(accountId));
    if (selection != null) return ActivityReading.values.where((r) => selection.contains(r.name)).toSet();
    return {if (prefs.getBool(_setupKey(accountId)) == true || prefs.getBool(_extraKey(accountId)) == true) ActivityReading.steps, if (prefs.getBool(_extraKey(accountId)) == true) ...[
      ActivityReading.distance, ActivityReading.restingPulse,
    ]};
  }

  Future<void> configure() => _health.configure();

  Future<Set<ActivityReading>> _granted(Set<ActivityReading> selected) async {
    if (isAppleHealth) return selected; // iOS deliberately hides read authorization.
    final granted = <ActivityReading>{};
    for (final reading in selected) {
      try {
        if (await _health.hasPermissions([_type(reading)]) == true) granted.add(reading);
      } catch (_) { /* Unavailable data type is not read. */ }
    }
    return granted;
  }

  Future<bool?> hasReadAccess({required String accountId}) async {
    if (!isSupported) return false;
    final selected = await selectedReadings(accountId: accountId);
    if (selected.isEmpty) return false;
    if (isAppleHealth) {
      return (await SharedPreferences.getInstance()).getBool(_setupKey(accountId)) == true ? null : false;
    }
    await configure();
    if (await _health.getHealthConnectSdkStatus() != HealthConnectSdkStatus.sdkAvailable) return false;
    return (await _granted(selected)).isNotEmpty;
  }

  Future<bool> requestReadAccess({required String accountId, Set<ActivityReading>? readings}) async {
    if (!isSupported) return false;
    final selected = readings ?? await selectedReadings(accountId: accountId);
    final prefs = await SharedPreferences.getInstance();
    if (selected.isEmpty) {
      await prefs.setStringList(_selectionKey(accountId), []);
      await prefs.remove(_setupKey(accountId));
      return false;
    }
    await configure();
    if (!isAppleHealth) {
      final status = await _health.getHealthConnectSdkStatus();
      if (status == HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired) {
        await _health.installHealthConnect();
        throw StateError('Health Connect güncellemesi gerekiyor.');
      }
      if (status != HealthConnectSdkStatus.sdkAvailable) throw StateError('Health Connect kullanılamıyor.');
      if (selected.contains(ActivityReading.steps)) await Permission.activityRecognition.request();
    }
    // Save only the explicitly chosen read categories, never health values.
    await prefs.setStringList(_selectionKey(accountId), selected.map((r) => r.name).toList());
    final types = selected.map(_type).toList();
    bool authorized = false;
    try {
      authorized = await _health.requestAuthorization(types,
        permissions: List.filled(types.length, HealthDataAccess.READ));
    } catch (_) {
      // Android may grant only part of a request; recheck actual permissions.
      if (isAppleHealth) rethrow;
    }
    if (isAppleHealth) {
      if (authorized) await prefs.setBool(_setupKey(accountId), true);
      return authorized;
    }
    final any = (await _granted(selected)).isNotEmpty;
    if (any) await prefs.setBool(_setupKey(accountId),true);
    return any;
  }

  Future<void> disconnect({required String accountId}) async {
    final prefs=await SharedPreferences.getInstance();
    await prefs.setStringList(_selectionKey(accountId),[]);
    await prefs.remove(_setupKey(accountId));
    await prefs.remove(_extraKey(accountId));
  }

  Future<List<HealthDataPoint>> _read(ActivityReading reading, Set<ActivityReading> granted,
      DateTime start, DateTime end) async {
    if (!granted.contains(reading)) return [];
    try {
      final rows = (await _health.getHealthDataFromTypes(
        types: [_type(reading)], startTime: start, endTime: end)).toList();
      rows.sort((a,b)=>b.dateTo.compareTo(a.dateTo));
      return rows;
    } catch (_) { return []; }
  }

  Future<double?> _latestValue(ActivityReading reading, Set<ActivityReading> granted,
      DateTime start, DateTime end) async {
    for (final row in await _read(reading, granted, start, end)) {
      final value = row.value;
      if (value is NumericHealthValue) {
        final n = value.numericValue.toDouble();
        if (n.isFinite && n >= 0) return n;
      }
    }
    return null;
  }

  Future<HealthActivitySummary> readToday({required String accountId}) async {
    if (!isSupported) throw UnsupportedError('Health data unavailable');
    await configure();
    final selected = await selectedReadings(accountId: accountId);
    final granted = await _granted(selected);
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    int? steps;
    if (granted.contains(ActivityReading.steps)) {
      try { steps = await _health.getTotalStepsInInterval(start, now); } catch (_) {}
    }
    final readings=await Future.wait([
      _latestValue(ActivityReading.distance, granted, start, now),
      _latestValue(ActivityReading.restingPulse, granted, start, now),
      _latestValue(ActivityReading.pulse, granted, start, now),
    ]);
    final distance=readings[0], resting=readings[1], pulse=readings[2];
    // A sleep interval may cross midnight. Report the latest record, not a
    // misleading daily sum of overlapping device records.
    final sleep = await _read(ActivityReading.sleep, granted, now.subtract(const Duration(hours: 24)), now);
    final workout = await _read(ActivityReading.workout, granted, start, now);
    int? sleepMinutes;
    if (sleep.isNotEmpty) {
      final minutes = sleep.first.dateTo.difference(sleep.first.dateFrom).inMinutes;
      if (minutes >= 0) sleepMinutes = minutes;
    }
    return HealthActivitySummary(steps: steps, measuredAt: now, distanceMeters: distance,
      restingHeartRate: resting, heartRate: pulse, sleepMinutes: sleepMinutes,
      workoutAt: workout.isEmpty ? null : workout.first.dateTo,
      extraEnabled: selected.any((r) => r != ActivityReading.steps));
  }
}
