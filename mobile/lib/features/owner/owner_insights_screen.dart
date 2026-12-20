import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/utils/membership_selection.dart';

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
        .select('id,full_name,phone')
        .eq('role', 'member')
        .order('full_name');
    final result = <Map<String, dynamic>>[];
    final since = DateTime.now()
        .subtract(const Duration(days: 30))
        .toUtc()
        .toIso8601String();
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
          .gte('checked_in_at', since)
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
    if (value == null) return 'Son 30 günde giriş yok';
    final date = DateTime.tryParse(value.toString())?.toLocal();
    if (date == null) return 'Tarih bilinmiyor';
    return 'Son giriş: ${date.day}.${date.month}.${date.year}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Üye takibi'), actions: [
      IconButton(onPressed: () => setState(_load), icon: const Icon(Icons.refresh)),
    ]),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return const Center(child: Text('Üye takip verileri yüklenemedi.'));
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
          if (visit == null || now.difference(visit).inDays >= 14) inactive.add(row);
        }
        Widget metric(String title, int count, IconData icon) => Expanded(child: Card(
          child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
            Icon(icon), const SizedBox(height: 6),
            Text('$count', style: Theme.of(context).textTheme.headlineSmall),
            Text(title, textAlign: TextAlign.center),
          ])),
        ));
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
        return ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [
            metric('Süresi dolan / üyeliği olmayan', expired.length, Icons.event_busy),
            metric('7 gün içinde bitecek', ending.length, Icons.warning_amber),
            metric('14+ gündür gelmeyen', inactive.length, Icons.person_off),
          ]),
          section('Üyeliği bitmek üzere', ending, 'Yakında bitecek üyelik yok.'),
          section('Üyeliği sona eren / olmayan', expired, 'Bu grupta üye yok.'),
          section('Son 14 gündür gelmeyenler', inactive, 'Düzenli ziyaret görünüyor.'),
        ]);
      },
    ),
  );
}
