import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/member/workout_history_data.dart';

void main() {
  test('manual and program-linked movement names are resolved', () {
    expect(workoutExercise({'exercises': {'name': 'Row'}})['name'], 'Row');
    expect(workoutExercise({'exercises': null, 'workout_items': {'exercises': {'name': 'Curl'}}})['name'], 'Curl');
    expect(workoutExercise({'exercises': null, 'workout_items': null}), isEmpty);
  });
}
