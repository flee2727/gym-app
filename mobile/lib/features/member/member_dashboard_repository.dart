import 'package:supabase_flutter/supabase_flutter.dart';

class MemberDashboard {
  const MemberDashboard({this.name = 'Üye', this.remainingDays, this.occupancyPercent, this.error});
  final String name;
  final int? remainingDays;
  final int? occupancyPercent;
  final String? error;
}

class MemberDashboardRepository {
  MemberDashboardRepository(this._client);
  final SupabaseClient _client;

  Future<MemberDashboard> load() async {
    final user = _client.auth.currentUser;
    if (user == null) return const MemberDashboard(error: 'Oturum bulunamadı.');
    try {
      final profile = await _client.from('profiles').select('full_name').eq('id', user.id).maybeSingle();
      final memberships = await _client.from('memberships')
        .select('ends_at,status')
        .eq('member_id', user.id)
        .eq('status', 'active')
        .order('ends_at', ascending: false)
        .limit(1);
      int? remaining;
      if ((memberships as List).isNotEmpty) {
        final end = DateTime.parse(memberships.first['ends_at'] as String).toLocal();
        remaining = end.difference(DateTime.now()).inDays;
        if (remaining < 0) remaining = 0;
      }
      final settings = await _client.from('gym_settings').select('capacity').limit(1);
      final capacity = (settings as List).isEmpty ? 0 : (settings.first['capacity'] as num).toInt();
      final open = await _client.from('checkins').select('id').isFilter('checked_out_at', 'is', null);
      final occupancy = capacity > 0 ? (((open as List).length / capacity) * 100).round().clamp(0, 100) : null;
      return MemberDashboard(
        name: (profile?['full_name'] as String?) ?? 'Üye',
        remainingDays: remaining,
        occupancyPercent: occupancy,
      );
    } catch (_) {
      return const MemberDashboard(error: 'Bilgiler yüklenemedi. Veritabanı kurulumunu kontrol et.');
    }
  }
}
