import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';

String newWorkoutRecordId() {
  final random=Random.secure();
  final bytes=List<int>.generate(16,(_)=>random.nextInt(256));
  bytes[6]=(bytes[6]&0x0f)|0x40;bytes[8]=(bytes[8]&0x3f)|0x80;
  final hex=bytes.map((v)=>v.toRadixString(16).padLeft(2,'0')).join();
  return '${hex.substring(0,8)}-${hex.substring(8,12)}-${hex.substring(12,16)}-${hex.substring(16,20)}-${hex.substring(20)}';
}

/// Only non-medical workout logs are buffered, scoped to a single account.
/// Stable record IDs permit retry after an interrupted server response.
class OfflineWorkoutQueue {
  OfflineWorkoutQueue({required this.prefs,required this.accountId});
  final SharedPreferences prefs;
  final String accountId;
  String get _key=>'offline_workouts_v1_$accountId';
  String get _enabledKey=>'offline_workouts_enabled_$accountId';
  bool get enabled=>prefs.getBool(_enabledKey)??false;
  List<Map<String,dynamic>> get records {
    final raw=prefs.getString(_key);
    if(raw==null)return [];
    final rows=List<Map<String,dynamic>>.from((jsonDecode(raw) as List).map((e)=>Map<String,dynamic>.from(e as Map)));
    if(rows.any((r)=>r['member_id']!=accountId||r['id']==null))throw StateError('Queue account mismatch');
    return rows;
  }
  Future<void> setEnabled(bool value)async {
    if(!value&&records.isNotEmpty)throw StateError('Pending records must be handled first');
    if(!await prefs.setBool(_enabledKey,value))throw StateError('Could not persist preference');
  }
  Future<void> append(List<Map<String,dynamic>> values)async {
    if(!enabled||values.any((r)=>r['member_id']!=accountId||r['id']==null))throw StateError('Offline queue is unavailable');
    final combined=[...records,...values];
    if(combined.length>400)throw StateError('Offline queue full');
    if(!await prefs.setString(_key,jsonEncode(combined)))throw StateError('Could not persist records');
  }
  Future<void> flush({required String? Function() currentAccount,required Future<void> Function(List<Map<String,dynamic>>) send})async {
    final pending=records;
    if(pending.isEmpty)return;
    if(!enabled||currentAccount()!=accountId)throw StateError('Account changed');
    await send(pending);
    if(currentAccount()!=accountId)throw StateError('Account changed');
    // Preserve any new entries appended while the network operation ran.
    final completed=pending.map((r)=>r['id']).toSet();
    final remaining=records.where((r)=>!completed.contains(r['id'])).toList();
    if(!await prefs.setString(_key,jsonEncode(remaining)))throw StateError('Could not clear synced entries');
  }
  Future<void> discard()async {if(!await prefs.remove(_key))throw StateError('Could not discard local records');}
}
