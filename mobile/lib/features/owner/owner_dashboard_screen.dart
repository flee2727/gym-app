import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/role_navigation_bar.dart';
import '../member/member_notifications_screen.dart';
import 'owner_ai_assistant_screen.dart';
import 'owner_members_screen.dart';
import 'owner_membership_screen.dart';
import 'owner_operations_screen.dart';
import 'owner_staff_management_screen.dart';
import 'group_classes_screen.dart';

class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({super.key});
  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  late Future<int> _memberCount;
  late Future<int?> _occupancy;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    final client = Supabase.instance.client;
    _memberCount = client.from('profiles').select('id').eq('role', 'member').count().then((r) => r.count);
    _occupancy = client.rpc('get_gym_occupancy').then((v) => v as int?);
  }

  void _open(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Row(children: [
        Icon(Icons.bolt, color: AppTheme.lime), SizedBox(width: 8),
        Text('H2H YÖNETİM', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .8)),
      ]),
      actions: [
        IconButton(tooltip: 'Bildirimler', icon: const Icon(Icons.notifications_outlined),
          onPressed: () => _open(const NotificationInboxScreen())),
        IconButton(onPressed: () => setState(_refresh), icon: const Icon(Icons.refresh), tooltip: 'Yenile'),
        IconButton(onPressed: () => Supabase.instance.client.auth.signOut(),
          icon: const Icon(Icons.logout), tooltip: 'Çıkış yap'),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
      children: [
        const Text('KONTROL MERKEZİ', style: TextStyle(color: AppTheme.lime, fontWeight: FontWeight.w900, letterSpacing: 1.7, fontSize: 11)),
        const SizedBox(height: 6),
        Text('Salonun genel durumu', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: _metric('Toplam üye', _memberCount, Icons.groups_2)),
          const SizedBox(width: 10),
          Expanded(child: _metric('Anlık doluluk', _occupancy, Icons.directions_walk, suffix: '%')),
        ]),
        const SizedBox(height: 18),
        _sectionTitle('HIZLI ERİŞİM'),
        const SizedBox(height: 9),
        _action(Icons.people_alt_outlined, 'Tüm üyeler', 'Üye ara, üyelik durumlarını görüntüle', () => _open(const OwnerMembersScreen())),
        _action(Icons.calendar_month_outlined, 'Ders ve programlar', 'Grup dersleri, saatler ve kontenjanlar', () => _open(const GroupClassesScreen())),
        _action(Icons.badge_outlined, 'Personel yönetimi', 'Personel hesapları, görevler ve danışan atamaları', () => _open(const OwnerStaffManagementScreen())),
        _action(Icons.tune, 'Salon işlemleri', 'Duyurular, talepler, vardiyalar ve salon ayarları', () => _open(const OwnerOperationsScreen())),
        const SizedBox(height: 16),
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.all(14),
            leading: const CircleAvatar(backgroundColor: AppTheme.accentSoft, child: Icon(Icons.auto_awesome, color: AppTheme.lime)),
            title: const Text('Yönetim AI asistanı', style: TextStyle(fontWeight: FontWeight.w900)),
            subtitle: const Text('Ders, katılım, vardiya ve salon doluluğu hakkında sorular sor.'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(const OwnerAiAssistantScreen()),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: ListTile(
            leading: const Icon(Icons.card_membership, color: AppTheme.lime),
            title: const Text('Üyelik ve paketler', style: TextStyle(fontWeight: FontWeight.w800)),
            subtitle: const Text('Paketleri ve üyelik sürelerini yönet.'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(const OwnerMembershipScreen()),
          ),
        ),
      ],
    ),
    bottomNavigationBar: RoleNavigationBar(
      currentIndex: 0,
      destinations: const [
        NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Genel'),
        NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Üyeler'),
        NavigationDestination(icon: Icon(Icons.event_outlined), selectedIcon: Icon(Icons.event), label: 'Program'),
        NavigationDestination(icon: Icon(Icons.badge_outlined), selectedIcon: Icon(Icons.badge), label: 'Personel'),
        NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view), label: 'İşlemler'),
      ],
      onSelected: (index) {
        final page = switch (index) {
          1 => const OwnerMembersScreen(),
          2 => const GroupClassesScreen(),
          3 => const OwnerStaffManagementScreen(),
          4 => const OwnerOperationsScreen(),
          _ => null,
        };
        if (page != null) _open(page);
      },
    ),
  );

  Widget _metric(String title, Future<int?> future, IconData icon, {String suffix = ''}) => Card(
    child: Padding(
      padding: const EdgeInsets.all(15),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: AppTheme.lime, size: 22),
        const SizedBox(height: 12),
        FutureBuilder<int?>(
          future: future,
          builder: (context, s) => Text(
            s.hasError ? '—' : s.connectionState != ConnectionState.done ? '…' : '${s.data ?? 0}$suffix',
            style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900),
          ),
        ),
        const SizedBox(height: 3),
        Text(title, style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
      ]),
    ),
  );

  Widget _sectionTitle(String value) => Text(value, style: const TextStyle(color: AppTheme.lime, fontWeight: FontWeight.w900, letterSpacing: 1.2, fontSize: 11));

  Widget _action(IconData icon, String title, String subtitle, VoidCallback onTap) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: ListTile(
      onTap: onTap,
      leading: CircleAvatar(backgroundColor: AppTheme.accentSoft, child: Icon(icon, color: AppTheme.lime)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 11, color: AppTheme.muted)),
      trailing: const Icon(Icons.chevron_right),
    ),
  );
}
