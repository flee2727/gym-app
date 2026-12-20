import '../owner/owner_staff_calendar_screen.dart';
import '../owner/member_inactivity.dart';
import '../member/pt_messaging_screen.dart';
import 'weekly_service_plan_screen.dart';
import 'member_shared_activity_screen.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/mix4_ui.dart';
import '../../core/theme/app_theme.dart';
import 'pt_program_editor_screen.dart';
import 'pt_appointments_screen.dart';
import 'dietitian_plan_editor_screen.dart';
import 'dietitian_plan_history_screen.dart';
import 'pt_member_progress_screen.dart';
import 'staff_availability_manage_screen.dart';
import '../auth/auth_repository.dart';
import '../member/member_notifications_screen.dart';

class StaffDashboardScreen extends StatefulWidget {
  const StaffDashboardScreen({super.key, required this.role, this.loadStudents, this.pages});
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
    final assignments = await client.from('pt_assignments')
      .select('member_id')
      .eq('staff_id', userId)
      .eq('staff_role', widget.role)
      .eq('active', true);
    final ids = assignments.map((row) => row['member_id'] as String).toList();
    if (ids.isEmpty) return [];
    final profiles = await client.from('profiles')
      .select('id,full_name,phone,created_at')
      .inFilter('id', ids)
      .order('full_name');
    final result = List<Map<String, dynamic>>.from(profiles);
    if (_isPt) {
      for (final profile in result) {
        final visits = await client.from('checkins').select('checked_in_at')
            .eq('member_id', profile['id']).order('checked_in_at', ascending: false).limit(1);
        profile['last_checkin'] = visits.isEmpty ? null : visits.first['checked_in_at'];
      }
    }
    return result;
  }

  Future<void> _editNutritionRules(String memberId, String memberName) async {
    final calories = TextEditingController();
    final restrictions = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('$memberName için beslenme hedefi'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: calories, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Günlük hedef kalori (isteğe bağlı)')),
          const SizedBox(height: 10),
          TextField(controller: restrictions, maxLines: 3,
            decoration: const InputDecoration(labelText: 'Beslenme notları / kısıtlamalar')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Kaydet')),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        final client = Supabase.instance.client;
        await client.from('ai_rules').upsert({
          'staff_id': client.auth.currentUser!.id,
          'member_id': memberId,
          'target_calories': int.tryParse(calories.text),
          'restrictions': restrictions.text.trim(),
          'comment_tone': 'supportive',
        }, onConflict: 'staff_id,member_id');
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Beslenme hedefleri kaydedildi.')),
        );
      } catch (_) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Hedef kaydedilemedi. Diyetisyen atamasını kontrol et.')),
        );
      }
    }
    calories.dispose();
    restrictions.dispose();
  }

  Future<List<Map<String, dynamic>>> _loadMeals(String memberId) async {
    final rows = await Supabase.instance.client.from('meals')
      .select('id,meal_type,description,eaten_at')
      .eq('member_id', memberId)
      .order('eaten_at', ascending: false)
      .limit(20);
    return List<Map<String, dynamic>>.from(rows);
  }

  @override
  Widget build(BuildContext context) {
    if (!_isPt) return _studentsScreen(context);
    final pages = widget.pages ?? <Widget>[
      _studentsScreen(context),
      const OwnerStaffCalendarScreen(ownerControls: false, ptControls: true, availabilityControls: true),
      const PtAppointmentsScreen(),
      const PtMessagingScreen(),
      const NotificationInboxScreen(),
    ];
    const labels = ['Danışanlar', 'Takvim', 'Randevular', 'Mesajlar', 'Bildirimler'];
    const icons = [Icons.people_outline, Icons.calendar_month_outlined,
      Icons.event_available_outlined, Icons.chat_bubble_outline, Icons.notifications_none];
    return Scaffold(
      appBar: AppBar(title: const Text('Antrenör'), actions: [
        IconButton(tooltip: 'Çıkış yap', onPressed: () => AuthRepository(Supabase.instance.client).signOut(), icon: const Icon(Icons.logout_rounded)),
      ]),
      body: IndexedStack(index: _section, children: [
        for (var i = 0; i < pages.length; i++)
          if (_openedSections.contains(i)) TickerMode(enabled: _section == i, child: pages[i])
          else const SizedBox.shrink(),
      ]),
      bottomNavigationBar: Material(color: AppTheme.panel, child: SafeArea(top: false,
        child: Row(children: [
          for (var i = 0; i < labels.length; i++) Expanded(child: InkWell(
            onTap: () => setState(() { _section = i; _openedSections.add(i); }),
            child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Column(
              mainAxisSize: MainAxisSize.min, children: [
                Icon(icons[i], size: 21, color: i == _section ? AppTheme.lime : AppTheme.muted),
                Text(labels[i], maxLines: 2, softWrap: true,
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: i == _section ? AppTheme.lime : AppTheme.muted)),
              ],
            )),
          )),
        ]))),
    );
  }

  Widget _studentsScreen(BuildContext context) => Scaffold(
    appBar: _isPt ? null : mix4AppBar(
      title: _isPt ? 'Antrenör' : 'Diyetisyen',
      eyebrow: 'H2H PERSONEL',
      icon: _isPt ? Icons.fitness_center_rounded : Icons.restaurant_menu_rounded,
      actions: [
        IconButton(
          tooltip: 'Personel takvimi',
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => OwnerStaffCalendarScreen(
              ownerControls: false, ptControls: _isPt, availabilityControls: true,
            ),
          )),
          icon: const Icon(Icons.calendar_month_outlined),
        ),
        if (_isPt)
          IconButton(
            tooltip: 'PT mesajları',
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const PtMessagingScreen(),
            )),
            icon: const Icon(Icons.chat_bubble_outline),
          ),
        IconButton(tooltip: 'Bildirimler', onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationInboxScreen())), icon: const Icon(Icons.notifications_none_rounded)),
        IconButton(tooltip: 'Üyelere açık çalışma saatlerim', onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StaffAvailabilityManageScreen())), icon: const Icon(Icons.schedule_rounded)),
        if (_isPt) IconButton(tooltip: 'Birebir randevular', onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PtAppointmentsScreen())), icon: const Icon(Icons.event_available_rounded)),
        IconButton(tooltip: 'Çıkış yap', onPressed: () => AuthRepository(Supabase.instance.client).signOut(), icon: const Icon(Icons.logout_rounded)),
      ],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _students,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return const Mix4EmptyState(icon: Icons.cloud_off_rounded, title: 'Danışanlar yüklenemedi', message: 'Atamaları ve bağlantını kontrol edip yeniden dene.');
        final students = snapshot.data ?? [];
        if (students.isEmpty) return const Mix4EmptyState(icon: Icons.people_outline_rounded, title: 'Henüz danışan yok', message: 'Salon sahibi sana üye atadığında burada görünecek.');
        final inactive = students.where((student) => isMemberInactive(
          now: DateTime.now(),
          lastVisit: DateTime.tryParse(student['last_checkin']?.toString() ?? ''),
          registeredAt: DateTime.tryParse(student['created_at']?.toString() ?? ''),
        )).toList();
        return ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 28), children: [
          if (_isPt) Card(child: ExpansionTile(
            initiallyExpanded: inactive.isNotEmpty,
            leading: const Icon(Icons.person_off_outlined),
            title: Text('14 günü aşan ziyaret arası: ${inactive.length}'),
            children: [
              if (inactive.isEmpty) const ListTile(title: Text('Bu grupta danışan yok.')),
              for (final member in inactive) ListTile(title: Text(member['full_name'] as String? ?? 'Danışan'),
                subtitle: Text(member['last_checkin'] == null ? 'Henüz giriş kaydı yok' : 'Son giriş: ${DateTime.parse(member['last_checkin'].toString()).toLocal().toString().split(' ').first}')),
            ],
          )),
          Mix4PageHeader(
            eyebrow: _isPt ? 'PT PANELİ' : 'DİYETİSYEN PANELİ',
            title: _isPt ? 'Öğrencilerim' : 'Danışanlarım',
            subtitle: _isPt ? 'Program, gelişim ve antrenman kayıtlarını tek yerden yönet.' : 'Beslenme planlarını ve öğün kayıtlarını tek yerden yönet.',
            trailing: Mix4Badge(label: '${students.length} AKTİF'),
          ),
          const SizedBox(height: 18),
          ...students.map((student) => Card(
            child: ExpansionTile(
              leading: CircleAvatar(backgroundColor: AppTheme.lime.withValues(alpha: .13), child: const Icon(Icons.person, color: AppTheme.lime)),
              title: Text(student['full_name'] as String? ?? 'Üye'),
              subtitle: Text(student['phone'] as String? ?? 'Telefon bilgisi yok'),
              children: [
                if (_isPt) ListTile(
                  leading: const Icon(Icons.edit_note),
                  title: const Text('Kişiye özel program oluştur'),
                  onTap: () async {
                    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
                      builder: (_) => PtProgramEditorScreen(
                        memberId: student['id'] as String,
                        memberName: student['full_name'] as String? ?? 'Danışan',
                      ),
                    ));
                    if (changed == true && mounted) setState(() {});
                  },
                ),
                if (!_isPt) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => DietitianPlanHistoryScreen(
                            memberId: student['id'] as String,
                            memberName: student['full_name'] as String? ?? 'Danışan',
                          ),
                        )),
                        icon: const Icon(Icons.history),
                        label: const Text('Beslenme planı geçmişi'),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.icon(
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => DietitianPlanEditorScreen(
                            memberId: student['id'] as String,
                            memberName: student['full_name'] as String? ?? 'Danışan',
                          ),
                        )),
                        icon: const Icon(Icons.restaurant_menu),
                        label: const Text('Kişiye özel beslenme planı oluştur'),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () => _editNutritionRules(student['id'] as String, student['full_name'] as String? ?? 'Danışan'),
                        icon: const Icon(Icons.tune),
                        label: const Text('Beslenme hedeflerini düzenle'),
                      ),
                    ),
                  ),
                  FutureBuilder<List<Map<String, dynamic>>>(
                    future: _loadMeals(student['id'] as String),
                    builder: (context, meals) {
                      if (meals.connectionState != ConnectionState.done) return const Padding(
                        padding: EdgeInsets.all(16), child: CircularProgressIndicator());
                      if (meals.hasError) return const ListTile(title: Text('Beslenme kayıtları yüklenemedi.'));
                      final rows = meals.data ?? [];
                      if (rows.isEmpty) return const ListTile(title: Text('Henüz öğün kaydı yok.'));
                      return Column(children: rows.map((meal) => ListTile(
                        leading: const Icon(Icons.restaurant),
                        title: Text(meal['meal_type'] as String),
                        subtitle: Text(meal['description'] as String),
                      )).toList());
                    },
                  ),
                ] else
                  FutureBuilder<List<Map<String, dynamic>>>(
                    future: Supabase.instance.client.from('workout_programs')
                      .select('id,name,active,created_at')
                      .eq('member_id', student['id'])
                      .order('created_at', ascending: false),
                    builder: (context, programs) {
                      if (programs.connectionState != ConnectionState.done) return const Padding(
                        padding: EdgeInsets.all(16), child: CircularProgressIndicator());
                      final rows = programs.data ?? [];
                      if (rows.isEmpty) return const ListTile(title: Text('Henüz program oluşturulmamış.'));
                      return Column(children: rows.map((p) => ListTile(
                        leading: const Icon(Icons.fitness_center),
                        title: Text(p['name'] as String),
                        subtitle: Text((p['active'] == true) ? 'Aktif program' : 'Pasif program'),
                      )).toList());
                    },
                  ),
                if (_isPt) Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => PtMemberProgressScreen(
                          memberId: student['id'] as String,
                          memberName: student['full_name'] as String? ?? 'Üye',
                        ),
                      )),
                      icon: const Icon(Icons.insights),
                      label: const Text('Gelişim ve ölçüm takibi'),
                    ),
                  ),
                ),
                if (_isPt) ...[
                      ListTile(
                        leading: const Icon(Icons.calendar_view_week),
                        title: const Text('Haftalık hizmet planı'),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => WeeklyServicePlanScreen(
                            memberId: student['id'] as String,
                            memberName: student['full_name'] as String? ?? 'Üye',
                            canEdit: true,
                          ),
                        )),
                      ),
                      ListTile(
                        leading: const Icon(Icons.directions_walk),
                        title: const Text('Paylaşılan aktivite'),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => MemberSharedActivityScreen(
                            memberId: student['id'] as String,
                            memberName: student['full_name'] as String? ?? 'Üye',
                          ),
                        )),
                      ),
                ],
                if (_isPt) FutureBuilder<List<Map<String, dynamic>>>(
                  future: Supabase.instance.client.from('workout_logs')
                    .select('performed_at,set_number,reps,weight,exercises(name)')
                    .eq('member_id', student['id'])
                    .order('performed_at', ascending: false)
                    .limit(15)
                    .then((rows) => List<Map<String, dynamic>>.from(rows)),
                  builder: (context, logs) {
                    if (logs.connectionState != ConnectionState.done) return const Padding(
                      padding: EdgeInsets.all(12), child: LinearProgressIndicator());
                    if (logs.hasError) return const ListTile(title: Text('Antrenman geçmişi yüklenemedi.'));
                    final entries = logs.data ?? [];
                    if (entries.isEmpty) return const ListTile(title: Text('Henüz antrenman kaydı yok.'));
                    return Column(children: [
                      const ListTile(leading: Icon(Icons.insights), title: Text('Son antrenman kayıtları')),
                      ...entries.map((entry) {
                        final exercise = entry['exercises'] as Map? ?? {};
                        final date = DateTime.tryParse(entry['performed_at'] as String? ?? '')?.toLocal();
                        final stamp = date == null ? '' : '${date.day}.${date.month} • ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
                        return ListTile(
                          dense: true,
                          title: Text(exercise['name'] as String? ?? 'Egzersiz'),
                          subtitle: Text('${entry['reps']} tekrar • ${entry['weight']} kg • Set ${entry['set_number']}'),
                          trailing: Text(stamp),
                        );
                      }),
                    ]);
                  },
                ),
                if (!_isPt) FutureBuilder<List<Map<String, dynamic>>>(
                  future: Supabase.instance.client.from('water_logs')
                    .select('amount_ml,logged_at')
                    .eq('member_id', student['id'])
                    .order('logged_at', ascending: false)
                    .limit(12)
                    .then((rows) => List<Map<String, dynamic>>.from(rows)),
                  builder: (context, water) {
                    if (water.connectionState != ConnectionState.done) return const Padding(
                      padding: EdgeInsets.all(12), child: LinearProgressIndicator());
                    final entries = water.data ?? [];
                    final total = entries.fold<int>(0, (sum, row) => sum + (row['amount_ml'] as int? ?? 0));
                    return ListTile(
                      leading: const Icon(Icons.water_drop),
                      title: Text('Son 12 kayıtta ${total} ml su'),
                      subtitle: Text('${entries.length} su kaydı görüntülendi'),
                    );
                  },
                ),
              ],
            ),
          )),
        ]);
      },
    ),
  );
}
