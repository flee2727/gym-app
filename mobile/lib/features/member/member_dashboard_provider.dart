import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'member_dashboard_repository.dart';

final memberDashboardProvider = FutureProvider<MemberDashboard>((ref) {
  return MemberDashboardRepository(Supabase.instance.client).load();
});
