import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/mix4_ui.dart';

import '../../core/utils/membership_selection.dart';
import 'member_inactivity.dart';

class OwnerInsightsScreen extends StatefulWidget {
  const OwnerInsightsScreen({super.key});
  @override
  State<OwnerInsightsScreen> createState() => _OwnerInsightsScreenState();
}

class _OwnerInsightsScreenState extends State<OwnerInsightsScreen> {
  late Future<List<Map<String, dynamic>>> _data;
  @override
  void initState() { super.initState(); _load(); }

  void _load() {
    _data = _fetch();
  }

  Future<List<Map<String, dynamic>>> _fetch() async {
    final client = Supabase.instance.client;
    final profiles = await client.from('profiles')
        .select('id,full_name,phone,created_at')
        .eq('role', 'member')
        .order('full_name');
    final result = <Map<String, dynamic>>[];
    for (final profile in profiles) {
      final id = profile['id'] as String;
      final memberships = await client.from('memberships')
          .select('starts_at,ends_at,status,membership_packages(name)')
          .eq('member_id', id)
          .order('ends_at', ascending: false);
      final membershipRows = List<Map<String, dynamic>>.from(memberships);
      final checkins = await client.from('checkins')
          .select('checked_in_at')
          .eq('member_id', id)
          .order('checked_in_at', ascending: false)
          .limit(1);
      result.add({
        ...Map<String, dynamic>.from(profile),
        'membership': selectPreferredMembership(membershipRows),
        'last_checkin': checkins.isEmpty ? null : checkins.first['checked_in_at'],
      });
    }
    return result;
  }

  String _lastVisit(dynamic value) {
    if (value == null) return 'Henüz giriş kaydı yok';
    final date = DateTime.tryParse(value.toString())?.toLocal();
    if (date == null) return 'Tarih bilinmiyor';
    return 'Son giriş: ${date.day}.${date.month}.${date.year}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: mix4AppBar(
      title: 'Üye takibi',
      eyebrow: 'SALON SAHİBİ',
      icon: Icons.insights_rounded,
      actions: [IconButton(onPressed: () => setState(_load), icon: const Icon(Icons.refresh_rounded))],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return const Mix4EmptyState(icon: Icons.cloud_off_rounded, title: 'Takip verileri yüklenemedi', message: 'Bağlantını kontrol edip yeniden dene.');
        final rows = snapshot.data ?? [];
        final now = DateTime.now();
        final expired = <Map<String, dynamic>>[];
        final ending = <Map<String, dynamic>>[];
        final inactive = <Map<String, dynamic>>[];
        for (final row in rows) {
          final membership = row['membership'] as Map<String, dynamic>?;
          final end = DateTime.tryParse(membership?['ends_at']?.toString() ?? '');
          final start = DateTime.tryParse(membership?['starts_at']?.toString() ?? '');
          if (membership == null || membership['status'] != 'active' || start == null || end == null || end.isBefore(now)) {
            expired.add(row);
          } else if (!start.isAfter(now) && end.difference(now).inDays <= 7) {
            ending.add(row);
          }
          final visit = DateTime.tryParse(row['last_checkin']?.toString() ?? '');
          final registered = DateTime.tryParse(row['created_at']?.toString() ?? '');
          if (isMemberInactive(now: now, lastVisit: visit, registeredAt: registered)) {
            inactive.add(row);
          }
        }
        Widget metric(String title, int count, IconData icon) => Expanded(
          child: SizedBox(height: 116, child: Mix4StatCard(label: title, value: '$count', icon: icon)),
        );
        Widget section(String title, List<Map<String, dynamic>> members, String empty) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 18),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            if (members.isEmpty) ListTile(title: Text(empty)),
            ...members.map((m) => ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person_outline)),
              title: Text(m['full_name'] as String? ?? 'Üye'),
              subtitle: Text('${m['phone'] ?? 'Telefon yok'} • ${_lastVisit(m['last_checkin'])}'),
            )),
          ],
        );
        return ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 28), children: [
          Mix4PageHeader(
            eyebrow: 'ÜYE SAĞLIĞI',
            title: 'Takip',
            subtitle: 'Üyelik süresi ve salon ziyaretlerine göre riskli üyeleri gör.',
            trailing: Mix4Badge(label: '${rows.length} ÜYE'),
          ),
          const SizedBox(height: 16),
          Row(children: [
            metric('Süresi dolan', expired.length, Icons.event_busy_rounded),
            const SizedBox(width: 8),
            metric('7 gün içinde', ending.length, Icons.warning_amber_rounded),
            const SizedBox(width: 8),
            metric('14+ gün gelmeyen', inactive.length, Icons.person_off_rounded),
          ]),
          section('14 günden uzun süredir gelmeyenler', inactive, 'Bu grupta üye yok.'),
          section('Üyeliği bitmek üzere', ending, 'Yakında bitecek üyelik yok.'),
          section('Üyeliği sona eren / olmayan', expired, 'Bu grupta üye yok.'),
        ]);
      },
    ),
  );
}
