import 'package:supabase_flutter/supabase_flutter.dart';

class StaffDashboardRepository {
  StaffDashboardRepository(this.client);
  final SupabaseClient client;

  Future<List<Map<String, dynamic>>> assignedStudents(String role) async {
    final uid = client.auth.currentUser?.id;
    if (uid == null) return [];
    final assignments = await client.from('pt_assignments').select('member_id')
      .eq('staff_id', uid).eq('staff_role', role).eq('active', true)
      .lte('starts_on', DateTime.now().toIso8601String().substring(0, 10))
      .or('ends_on.is.null,ends_on.gte.${DateTime.now().toIso8601String().substring(0, 10)}');
    final ids = assignments.map((row) => row['member_id'] as String).toList();
    if (ids.isEmpty) return [];
    final result = await client.from('profiles').select('id,full_name,phone').inFilter('id', ids);
    return List<Map<String, dynamic>>.from(result);
  }
}
