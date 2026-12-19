import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_app/features/member/offline_workout_queue.dart';

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  test('offline retry retains record ID and separates accounts',()async{
    SharedPreferences.setMockInitialValues({});
    final prefs=await SharedPreferences.getInstance();
    final queue=OfflineWorkoutQueue(prefs:prefs,accountId:'a');
    final other=OfflineWorkoutQueue(prefs:prefs,accountId:'b');
    await queue.setEnabled(true);
    final id=newWorkoutRecordId();
    await queue.append([{'id':id,'member_id':'a','reps':1}]);
    expect(other.records,isEmpty);
    final server=<String>{};
    await expectLater(queue.flush(currentAccount:()=>'a',send:(rows)async{server.add(rows.single['id'] as String);throw StateError('Response lost');}),throwsStateError);
    expect(queue.records.single['id'],id);
    await expectLater(queue.flush(currentAccount:()=>'b',send:(_)async{fail('Must not upload across accounts');}),throwsStateError);
    await queue.flush(currentAccount:()=>'a',send:(rows)async{server.add(rows.single['id'] as String);});
    expect(server.length,1);
    expect(queue.records,isEmpty);
  });
}
