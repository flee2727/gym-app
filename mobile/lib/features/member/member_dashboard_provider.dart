import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'member_dashboard_repository.dart';

final memberDashboardProvider = FutureProvider<MemberDashboard>((ref) {
  return MemberDashboardRepository(Supabase.instance.client).load();
});

final memberPtAccessProvider = FutureProvider.autoDispose<bool>((ref) async {
  final client = Supabase.instance.client;
  final uid = client.auth.currentUser?.id;
  if (uid == null) return false;
  return await client.rpc<bool>('member_has_active_pt', params: {
    'target_member': uid,
  });
});
