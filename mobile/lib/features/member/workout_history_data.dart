/// Both manually logged movements and movements linked to a trainer program.
Map<String, dynamic> workoutExercise(Map<String, dynamic> row) {
  final direct = row['exercises'];
  if (direct is Map && (direct['name']?.toString().trim().isNotEmpty ?? false)) {
    return Map<String, dynamic>.from(direct);
  }
  final item = row['workout_items'];
  final linked = item is Map ? item['exercises'] : null;
  if (linked is Map) return Map<String, dynamic>.from(linked);
  return <String, dynamic>{};
}

/// Group recorded sets by local calendar day and movement identity.
Map<String, Map<String, List<Map<String, dynamic>>>> groupWorkoutHistory(
    List<Map<String, dynamic>> rows) {
  final result = <String, Map<String, List<Map<String, dynamic>>>>{};
  for (final row in rows) {
    final date = DateTime.tryParse(row['performed_at']?.toString() ?? '')?.toLocal();
    final day = date == null ? 'Tarih bilinmiyor' : date.toIso8601String().substring(0, 10);
    final exercise = workoutExercise(row);
    final identity = (row['exercise_id'] ?? row['workout_item_id'] ?? exercise['name'] ?? row['id'] ?? 'unknown').toString();
    result.putIfAbsent(day, () => {}).putIfAbsent(identity, () => []).add(row);
  }
  return result;
}

String workoutSetSummary(List<Map<String, dynamic>> sets) {
  final repetitions = sets.map((row) => row['reps']).toSet();
  if (repetitions.length == 1 && repetitions.first != null) {
    return '${sets.length} set × ${repetitions.first} tekrar';
  }
  return '${sets.length} set';
}
