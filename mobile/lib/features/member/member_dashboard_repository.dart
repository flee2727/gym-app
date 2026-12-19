import 'package:supabase_flutter/supabase_flutter.dart';

class MemberDashboard {
  const MemberDashboard({
    this.name = 'Üye',
    this.membershipStart,
    this.membershipEnd,
    this.membershipStatus,
    this.occupancyPercent,
    this.error,
  });

  final String name;
  final DateTime? membershipStart;
  final DateTime? membershipEnd;
  final String? membershipStatus;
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
    DateTime? membershipStart;
    DateTime? membershipEnd;
    String? membershipStatus;
    String? loadError;

    // Fetch independent dashboard sections concurrently, preserving failures separately.
    await Future.wait([() async {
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
    }(), () async {
    try {
      final memberships = await _client
          .from('memberships')
          .select('starts_at,ends_at,status')
          .eq('member_id', user.id)
          .order('ends_at', ascending: false)
          .limit(20);

      final now = DateTime.now();
      DateTime? date(Object? raw) => DateTime.tryParse(raw?.toString() ?? '');
      final current = memberships.where((m) =>
        m['status'] == 'active' &&
        date(m['starts_at'])?.isAfter(now) == false &&
        date(m['ends_at'])?.isAfter(now) == true);
      final started = memberships.where((m) =>
        date(m['starts_at'])?.isAfter(now) == false);
      final row = current.isNotEmpty ? current.first :
        started.isNotEmpty ? started.first : memberships.isNotEmpty ? memberships.first : null;
      if (row != null) {
        membershipStart = date(row['starts_at']);
        membershipEnd = date(row['ends_at']);
        membershipStatus = row['status']?.toString();
      }
    } catch (_) {
      loadError = 'Üyelik bilgisi şu anda yüklenemedi.';
    }

    }()]);
    return MemberDashboard(
      name: name,
      membershipStart: membershipStart,
      membershipEnd: membershipEnd,
      membershipStatus: membershipStatus,
      error: loadError,
    );
  }
}
