import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/member/workout_history_data.dart';

void main() {
  test('same day and movement are grouped without merging different exercises', () {
    final rows = [
      {'exercise_id':'a','performed_at':'2026-12-18T14:00:00','reps':12},
      {'exercise_id':'a','performed_at':'2026-12-18T14:05:00','reps':12},
      {'exercise_id':'b','performed_at':'2026-12-18T14:10:00','reps':8},
      {'exercise_id':'a','performed_at':'2026-12-17T14:00:00','reps':10},
    ];
    final grouped = groupWorkoutHistory(rows);
    expect(grouped.length,2);
    expect(grouped['2026-12-18']!.length,2);
    expect(workoutSetSummary(grouped['2026-12-18']!['a']!), '2 set × 12 tekrar');
    expect(workoutSetSummary([{'reps':10},{'reps':12}]),'2 set');
  });
  test('manual and program-linked movement names are resolved', () {
    expect(workoutExercise({'exercises': {'name': 'Row'}})['name'], 'Row');
    expect(workoutExercise({'exercises': null, 'workout_items': {'exercises': {'name': 'Curl'}}})['name'], 'Curl');
    expect(workoutExercise({'exercises': null, 'workout_items': null}), isEmpty);
  });
}
