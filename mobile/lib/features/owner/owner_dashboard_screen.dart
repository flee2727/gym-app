import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/role_navigation_bar.dart';
import 'owner_membership_screen.dart';
import 'owner_staff_management_screen.dart';
import 'owner_operations_screen.dart';
import '../member/member_notifications_screen.dart';
import 'owner_ai_assistant_screen.dart';

class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({super.key});
  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  late Future<List<Map<String, dynamic>>> _members;
  late Future<int?> _occupancy;

  @override
  void initState() {
    super.initState();
    _members = _loadMembers();
    _occupancy = _loadOccupancy();
  }

  Future<List<Map<String, dynamic>>> _loadMembers() async {
    final client = Supabase.instance.client;
    final profiles = await client.from('profiles')
      .select('id,full_name,phone,role')
      .eq('role', 'member')
      .order('full_name');
    final profileRows = List<Map<String, dynamic>>.from(profiles);
    if (profileRows.isEmpty) return [];
    final ids = profileRows.map((row) => row['id'] as String).toList();
    final membershipRows = await client.from('memberships')
      .select('member_id,starts_at,ends_at,status')
      .inFilter('member_id', ids)
      .order('starts_at', ascending: false);
    final latestByMember = <String, Map<String, dynamic>>{};
    for (final row in membershipRows) {
      final memberId = row['member_id'] as String;
      latestByMember.putIfAbsent(memberId, () => Map<String, dynamic>.from(row));
    }
    return profileRows.map((profile) => {
      ...profile,
      'membership': latestByMember[profile['id']],
    }).toList();
  }

  Future<int?> _loadOccupancy() async {
    final value = await Supabase.instance.client.rpc('get_gym_occupancy');
    return value as int?;
  }

  void _refresh() => setState(() { _members = _loadMembers(); _occupancy = _loadOccupancy(); });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Row(children: [Icon(Icons.bolt, color: AppTheme.lime), SizedBox(width: 8), Text('H2H YÖNETİM', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .8))]),
      actions: [
        IconButton(tooltip: 'Bildirimler', icon: const Icon(Icons.notifications_outlined), onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationInboxScreen()))),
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
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
          children: [
            const Text('KONTROL MERKEZİ', style: TextStyle(color: AppTheme.lime, fontWeight: FontWeight.w800, letterSpacing: 1.8, fontSize: 11)),
            const SizedBox(height: 6),
            Text('Genel bakış', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 18),
            FutureBuilder<int?>(
              future: _occupancy,
              builder: (context, occupancy) => Card(
                child: ListTile(
                  leading: const Icon(Icons.groups_2, color: Color(0xFF20C5C7), size: 30),
                  title: const Text('Anlık salon doluluğu'),
                  subtitle: Text(occupancy.hasError ? 'Doluluğa şu an ulaşılamıyor.' : occupancy.data == null ? 'Salon kapasitesi tanımlanmamış.' : 'Kapasitenin ${occupancy.data}%’i dolu'),
                  trailing: occupancy.connectionState == ConnectionState.waiting
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(occupancy.data == null ? '—' : '${occupancy.data}%', style: Theme.of(context).textTheme.headlineSmall),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppTheme.accentSoft,
                  child: Icon(Icons.auto_awesome, color: AppTheme.lime),
                ),
                title: const Text('Yönetim AI asistanı'),
                subtitle: const Text('Dersler, katılım, vardiyalar ve salon doluluğu'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const OwnerAiAssistantScreen()),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Row(children: [
              Expanded(child: Text('Üye yönetimi', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
              Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7), decoration: BoxDecoration(color: AppTheme.lime.withValues(alpha: .13), borderRadius: BorderRadius.circular(20)), child: Text('${members.length} ÜYE', style: const TextStyle(color: AppTheme.lime, fontWeight: FontWeight.w900, fontSize: 11))),
            ]),
            const SizedBox(height: 10),
            const SizedBox(height: 12),
            if (members.isEmpty) const Card(child: ListTile(title: Text('Henüz üye bulunmuyor.'))),
            ...members.map((member) {
              final membership = member['membership'] as Map<String, dynamic>?;
              final start = membership == null ? null : DateTime.tryParse(membership['starts_at'] as String);
              final end = membership == null ? null : DateTime.tryParse(membership['ends_at'] as String);
              final now = DateTime.now();
              final remaining = end?.difference(now).inDays;
              final status = membership == null ? 'Üyelik yok' :
                (membership['status'] != 'active' ? 'Pasif' :
                  (start != null && start.isAfter(now) ? 'Başlangıç bekliyor' :
                    (end == null || end.isBefore(now) ? 'Süresi dolmuş' : '$remaining gün kaldı')));
              return Card(child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                leading: CircleAvatar(backgroundColor: AppTheme.lime.withValues(alpha: .14), child: const Icon(Icons.person, color: AppTheme.lime)),
                title: Text(member['full_name'] as String? ?? 'İsimsiz üye'),
                subtitle: Text('${member['phone'] ?? 'Telefon yok'} • $status'),
              ));
            }),
          ],
        );
      },
    ),
    bottomNavigationBar: RoleNavigationBar(
      currentIndex: 0,
      destinations: const [
        NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Genel'),
        NavigationDestination(icon: Icon(Icons.card_membership), selectedIcon: Icon(Icons.card_membership), label: 'Üyelikler'),
        NavigationDestination(icon: Icon(Icons.tune), selectedIcon: Icon(Icons.tune), label: 'İşlemler'),
        NavigationDestination(icon: Icon(Icons.groups), selectedIcon: Icon(Icons.groups), label: 'Personel'),
      ],
      onSelected: (index) {
        final page = index == 1 ? const OwnerMembershipScreen()
          : index == 2 ? const OwnerOperationsScreen()
          : index == 3 ? const OwnerStaffManagementScreen()
          : null;
        if (page != null) Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
      },
    ),
  );
}
