import 'package:supabase_flutter/supabase_flutter.dart';

class MemberDashboard {
  const MemberDashboard({
    this.name = 'Üye',
    this.remainingDays,
    this.occupancyPercent,
    this.error,
  });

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
    if (user == null) {
      return const MemberDashboard(error: 'Oturum bulunamadı.');
    }

    var name = 'Üye';
    int? remaining;
    int? occupancy;
    String? loadError;

    // Load each dashboard section independently. A failure in the optional
    // occupancy RPC must not hide the member's own membership information.
    try {
      final profile = await _client
          .from('profiles')
          .select('full_name')
          .eq('id', user.id)
          .maybeSingle();
      name = (profile?['full_name'] as String?) ?? 'Üye';
    } catch (_) {
      loadError = 'Profil adı şu anda yüklenemedi.';
    }

    try {
      final now = DateTime.now();
      final nowIso = now.toUtc().toIso8601String();
      final memberships = await _client
          .from('memberships')
          .select('ends_at,status')
          .eq('member_id', user.id)
          .eq('status', 'active')
          .lte('starts_at', nowIso)
          .gt('ends_at', nowIso)
          .order('ends_at', ascending: true)
          .limit(1);

      if (memberships.isNotEmpty) {
        final rawEnd = memberships.first['ends_at'];
        if (rawEnd is String) {
          final end = DateTime.parse(rawEnd).toLocal();
          remaining = end.difference(now).inDays;
          if (remaining < 0) remaining = 0;
        }
      }
    } catch (_) {
      loadError = 'Üyelik bilgisi şu anda yüklenemedi.';
    }

    try {
      occupancy = await _client.rpc('get_gym_occupancy') as int?;
    } catch (_) {
      // Occupancy is supplemental; keep the rest of the dashboard usable.
    }

    return MemberDashboard(
      name: name,
      remainingDays: remaining,
      occupancyPercent: occupancy,
      error: loadError,
    );
  }
}
