import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'owner_operations_screen.dart';

class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({super.key});
  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  late Future<List<Map<String, dynamic>>> _members;

  @override
  void initState() {
    super.initState();
    _members = _loadMembers();
  }

  Future<List<Map<String, dynamic>>> _loadMembers() async {
    final client = Supabase.instance.client;
    final profiles = await client.from('profiles')
      .select('id,full_name,phone,role')
      .eq('role', 'member')
      .order('full_name');
    final rows = <Map<String, dynamic>>[];
    for (final profile in profiles) {
      final memberships = await client.from('memberships')
        .select('ends_at,status')
        .eq('member_id', profile['id'])
        .order('ends_at', ascending: false)
        .limit(1);
      rows.add({...profile, 'membership': memberships.isEmpty ? null : memberships.first});
    }
    return rows;
  }

  void _refresh() => setState(() => _members = _loadMembers());

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('İşletme paneli'),
      actions: [
        IconButton(tooltip: 'Operasyonlar', icon: const Icon(Icons.admin_panel_settings), onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OwnerOperationsScreen()))),
        IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh), tooltip: 'Yenile'),
        IconButton(onPressed: () => Supabase.instance.client.auth.signOut(),
          icon: const Icon(Icons.logout), tooltip: 'Çıkış yap'),
      ],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _members,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) return const Center(child: Text('Üye listesi yüklenemedi. Yetkileri kontrol et.'));
        final members = snapshot.data ?? [];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Üyeler', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text('Toplam kayıtlı üye: ${members.length}'),
            const SizedBox(height: 12),
            if (members.isEmpty) const Card(child: ListTile(title: Text('Henüz üye bulunmuyor.'))),
            ...members.map((member) {
              final membership = member['membership'] as Map<String, dynamic>?;
              final end = membership == null ? null : DateTime.tryParse(membership['ends_at'] as String);
              final remaining = end?.difference(DateTime.now()).inDays;
              final status = membership == null ? 'Üyelik yok' :
                (membership['status'] == 'active' ? '${remaining == null ? 'Aktif' : (remaining < 0 ? 'Süresi dolmuş' : '$remaining gün kaldı')}' : 'Pasif');
              return Card(child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text(member['full_name'] as String? ?? 'İsimsiz üye'),
                subtitle: Text('${member['phone'] ?? 'Telefon yok'} • $status'),
              ));
            }),
          ],
        );
      },
    ),
  );
}
