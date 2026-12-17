import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/role_navigation_bar.dart';
import '../../core/widgets/motion_feedback.dart';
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
  int _currentIndex = 0;
  bool _pageVisible = true;

  void _selectTab(int index) {
    if (index == _currentIndex) return;
    setState(() { _pageVisible = false; _currentIndex = index; });
    Future<void>.delayed(const Duration(milliseconds: 55), () {
      if (mounted) setState(() => _pageVisible = true);
    });
  }

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    final client = Supabase.instance.client;
    _memberCount = client.from('profiles').select('id').eq('role', 'member').count().then((r) => r.count);
    _occupancy = client.rpc('get_gym_occupancy').then((v) => v as int?).catchError((_) => null);
  }

  void _openNotifications() => Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => const NotificationInboxScreen()),
  );

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      _homeContent(),
      const OwnerMembersScreen(),
      const GroupClassesScreen(),
      const OwnerStaffManagementScreen(),
      const OwnerOperationsScreen(),
    ];
    return Scaffold(
      appBar: _currentIndex == 0 ? AppBar(
        title: const Row(children: [
          Icon(Icons.bolt, color: AppTheme.lime), SizedBox(width: 8),
          Text('H2H YÖNETİM', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .8)),
        ]),
        actions: [
          IconButton(tooltip: 'Bildirimler', icon: const Icon(Icons.notifications_outlined), onPressed: _openNotifications),
          IconButton(onPressed: () => setState(_refresh), icon: const Icon(Icons.refresh), tooltip: 'Yenile'),
          IconButton(onPressed: () => Supabase.instance.client.auth.signOut(), icon: const Icon(Icons.logout), tooltip: 'Çıkış yap'),
        ],
      ) : null,
      body: AnimatedOpacity(
        opacity: _pageVisible ? 1 : 0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: AnimatedSlide(
          offset: _pageVisible ? Offset.zero : const Offset(0, .018),
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          child: IndexedStack(index: _currentIndex, children: pages),
        ),
      ),
      bottomNavigationBar: RoleNavigationBar(
        currentIndex: _currentIndex,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Genel'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Üyeler'),
          NavigationDestination(icon: Icon(Icons.event_outlined), selectedIcon: Icon(Icons.event), label: 'Program'),
          NavigationDestination(icon: Icon(Icons.badge_outlined), selectedIcon: Icon(Icons.badge), label: 'Personel'),
          NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view), label: 'İşlemler'),
        ],
        onSelected: _selectTab,
      ),
    );
  }

  Widget _homeContent() => ListView(
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
    children: [
      const Text('KONTROL MERKEZİ', style: TextStyle(color: AppTheme.lime, fontWeight: FontWeight.w900, letterSpacing: 1.7, fontSize: 11)),
      const SizedBox(height: 6),
      Text('Salonun genel durumu', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(child: AnimatedEntrance(delay: const Duration(milliseconds: 80), child: _metric('Toplam üye', _memberCount, Icons.groups_2))),
        const SizedBox(width: 10),
        Expanded(child: AnimatedEntrance(delay: const Duration(milliseconds: 150), child: _metric('Anlık doluluk', _occupancy, Icons.directions_walk, suffix: '%'))),
      ]),
      const SizedBox(height: 18),
      _sectionTitle('YÖNETİM ALANLARI'),
      const SizedBox(height: 9),
      AnimatedEntrance(delay: const Duration(milliseconds: 190), child: _action(Icons.people_alt_outlined, 'Üye yönetimi', 'Tüm üyeleri ara, filtrele ve üyelik durumlarını incele', () => _selectTab(1))),
      AnimatedEntrance(delay: const Duration(milliseconds: 250), child: _action(Icons.calendar_month_outlined, 'Ders ve programlar', 'Grup dersleri, saatler ve kontenjanlar', () => _selectTab(2))),
      AnimatedEntrance(delay: const Duration(milliseconds: 310), child: _action(Icons.badge_outlined, 'Personel yönetimi', 'Personel hesapları, görevler ve danışan atamaları', () => _selectTab(3))),
      AnimatedEntrance(delay: const Duration(milliseconds: 370), child: _action(Icons.tune, 'Salon işlemleri', 'Duyurular, talepler, vardiyalar ve salon ayarları', () => _selectTab(4))),
      const SizedBox(height: 16),
      AnimatedEntrance(delay: const Duration(milliseconds: 430), child: Card(
        child: ListTile(
          contentPadding: const EdgeInsets.all(14),
          leading: const CircleAvatar(backgroundColor: AppTheme.accentSoft, child: Icon(Icons.auto_awesome, color: AppTheme.lime)),
          title: const Text('Yönetim AI asistanı', style: TextStyle(fontWeight: FontWeight.w900)),
          subtitle: const Text('Ders, katılım, vardiya ve salon doluluğu hakkında sorular sor.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OwnerAiAssistantScreen())),
        ),
      )),
      const SizedBox(height: 10),
      AnimatedEntrance(delay: const Duration(milliseconds: 490), child: Card(
        child: ListTile(
          leading: const Icon(Icons.card_membership, color: AppTheme.lime),
          title: const Text('Üyelik ve paketler', style: TextStyle(fontWeight: FontWeight.w800)),
          subtitle: const Text('Paketleri ve üyelik sürelerini yönet.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OwnerMembershipScreen())),
        ),
      )),
    ],
  );

  Widget _metric(String title, Future<int?> future, IconData icon, {String suffix = ''}) => Card(
    child: Padding(
      padding: const EdgeInsets.all(15),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: AppTheme.lime, size: 22),
        const SizedBox(height: 12),
        FutureBuilder<int?>(
          future: future,
          builder: (context, s) {
            if (s.hasError) return const Text('—', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900));
            if (s.connectionState != ConnectionState.done) return const Text('…', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900));
            return TweenAnimationBuilder<int>(
              tween: IntTween(begin: 0, end: s.data ?? 0),
              duration: const Duration(milliseconds: 1050),
              curve: Curves.easeOutCubic,
              builder: (_, value, __) => Text('$value$suffix',
                style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900)),
            );
          },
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
