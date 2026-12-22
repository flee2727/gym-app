import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/mix4_ui.dart';
import '../auth/auth_repository.dart';
import '../member/member_notifications_screen.dart';
import '../member/pt_messaging_screen.dart';
import '../owner/owner_staff_calendar_screen.dart';
import 'pt_appointments_screen.dart';
import 'staff_availability_manage_screen.dart';
import 'staff_member_detail_screen.dart';

class StaffDashboardScreen extends StatefulWidget {
  const StaffDashboardScreen(
      {super.key, required this.role, this.loadStudents, this.pages});
  final String role;
  final Future<List<Map<String, dynamic>>> Function()? loadStudents;
  final List<Widget>? pages;
  @override
  State<StaffDashboardScreen> createState() => _StaffDashboardScreenState();
}

class _StaffDashboardScreenState extends State<StaffDashboardScreen> {
  late Future<List<Map<String, dynamic>>> _students;
  bool get _isPt => widget.role == 'pt';
  int _section = 0;
  final _openedSections = <int>{0};

  @override
  void initState() {
    super.initState();
    _students = widget.loadStudents?.call() ?? _loadStudents();
  }

  Future<List<Map<String, dynamic>>> _loadStudents() async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser!.id;
    final assignments = await client
        .from('pt_assignments')
        .select('member_id')
        .eq('staff_id', userId)
        .eq('staff_role', widget.role)
        .eq('active', true);
    final ids = assignments.map((row) => row['member_id'] as String).toList();
    if (ids.isEmpty) return [];
    final profiles = await client
        .from('profiles')
        .select('id,full_name,phone,created_at')
        .inFilter('id', ids)
        .order('full_name');
    return List<Map<String, dynamic>>.from(profiles);
  }

  @override
  Widget build(BuildContext context) {
    if (!_isPt) return _studentsScreen(context);
    final pages = widget.pages ??
        <Widget>[
          _studentsScreen(context),
          const OwnerStaffCalendarScreen(
              ownerControls: false,
              ptControls: true,
              availabilityControls: true),
          const PtAppointmentsScreen(),
          const PtMessagingScreen(),
          const NotificationInboxScreen(),
        ];
    const labels = [
      'Danışanlar',
      'Takvim',
      'Randevular',
      'Mesajlar',
      'Bildirimler'
    ];
    const icons = [
      Icons.people_outline,
      Icons.calendar_month_outlined,
      Icons.event_available_outlined,
      Icons.chat_bubble_outline,
      Icons.notifications_none
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Antrenör'), actions: [
        IconButton(
            tooltip: 'Çıkış yap',
            onPressed: () => AuthRepository(Supabase.instance.client).signOut(),
            icon: const Icon(Icons.logout_rounded)),
      ]),
      body: IndexedStack(index: _section, children: [
        for (var i = 0; i < pages.length; i++)
          if (_openedSections.contains(i))
            TickerMode(enabled: _section == i, child: pages[i])
          else
            const SizedBox.shrink(),
      ]),
      bottomNavigationBar: Material(
          color: AppTheme.panel,
          child: SafeArea(
              top: false,
              child: Row(children: [
                for (var i = 0; i < labels.length; i++)
                  Expanded(
                      child: InkWell(
                    onTap: () => setState(() {
                      _section = i;
                      _openedSections.add(i);
                    }),
                    child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icons[i],
                                size: 21,
                                color: i == _section
                                    ? AppTheme.lime
                                    : AppTheme.muted),
                            Text(labels[i],
                                maxLines: 2,
                                softWrap: true,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 10,
                                    color: i == _section
                                        ? AppTheme.lime
                                        : AppTheme.muted)),
                          ],
                        )),
                  )),
              ]))),
    );
  }

  Widget _studentsScreen(BuildContext context) => Scaffold(
        appBar: _isPt
            ? null
            : mix4AppBar(
                title: _isPt ? 'Antrenör' : 'Diyetisyen',
                eyebrow: 'H2H PERSONEL',
                icon: _isPt
                    ? Icons.fitness_center_rounded
                    : Icons.restaurant_menu_rounded,
                actions: [
                  IconButton(
                    tooltip: 'Personel takvimi',
                    onPressed: () =>
                        Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => OwnerStaffCalendarScreen(
                        ownerControls: false,
                        ptControls: _isPt,
                        availabilityControls: true,
                      ),
                    )),
                    icon: const Icon(Icons.calendar_month_outlined),
                  ),
                  if (_isPt)
                    IconButton(
                      tooltip: 'PT mesajları',
                      onPressed: () =>
                          Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => const PtMessagingScreen(),
                      )),
                      icon: const Icon(Icons.chat_bubble_outline),
                    ),
                  IconButton(
                      tooltip: 'Bildirimler',
                      onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => const NotificationInboxScreen())),
                      icon: const Icon(Icons.notifications_none_rounded)),
                  IconButton(
                      tooltip: 'Üyelere açık çalışma saatlerim',
                      onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) =>
                                  const StaffAvailabilityManageScreen())),
                      icon: const Icon(Icons.schedule_rounded)),
                  if (_isPt)
                    IconButton(
                        tooltip: 'Birebir randevular',
                        onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const PtAppointmentsScreen())),
                        icon: const Icon(Icons.event_available_rounded)),
                  IconButton(
                      tooltip: 'Çıkış yap',
                      onPressed: () =>
                          AuthRepository(Supabase.instance.client).signOut(),
                      icon: const Icon(Icons.logout_rounded)),
                ],
              ),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _students,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done)
              return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError)
              return const Mix4EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'Danışanlar yüklenemedi',
                  message:
                      'Atamaları ve bağlantını kontrol edip yeniden dene.');
            final students = snapshot.data ?? [];
            if (students.isEmpty)
              return const Mix4EmptyState(
                  icon: Icons.people_outline_rounded,
                  title: 'Henüz danışan yok',
                  message:
                      'Salon sahibi sana üye atadığında burada görünecek.');
            return ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                children: [
                  Mix4PageHeader(
                    eyebrow: _isPt ? 'PT PANELİ' : 'DİYETİSYEN PANELİ',
                    title: _isPt ? 'Öğrencilerim' : 'Danışanlarım',
                    subtitle: _isPt
                        ? 'Program, gelişim ve antrenman kayıtlarını tek yerden yönet.'
                        : 'Beslenme planlarını ve öğün kayıtlarını tek yerden yönet.',
                    trailing: Mix4Badge(label: '${students.length} AKTİF'),
                  ),
                  const SizedBox(height: 18),
                  ...students.map((student) => Card(
                          child: ListTile(
                        leading: CircleAvatar(
                            backgroundColor:
                                AppTheme.lime.withValues(alpha: .13),
                            child:
                                const Icon(Icons.person, color: AppTheme.lime)),
                        title: Text(student['full_name'] as String? ?? 'Üye'),
                        subtitle: Text(student['phone'] as String? ??
                            'Telefon bilgisi yok'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () =>
                            Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => StaffMemberDetailScreen(
                            memberId: student['id'] as String,
                            memberName:
                                student['full_name'] as String? ?? 'Üye',
                            isPt: _isPt,
                          ),
                        )),
                      ))),
                ]);
          },
        ),
      );
}
