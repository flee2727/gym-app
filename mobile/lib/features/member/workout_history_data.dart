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
