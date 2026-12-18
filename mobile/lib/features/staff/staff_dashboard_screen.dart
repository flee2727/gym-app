import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/role_navigation_bar.dart';
import 'pt_program_editor_screen.dart';
import 'pt_appointments_screen.dart';
import 'dietitian_plan_editor_screen.dart';
import 'dietitian_plan_history_screen.dart';
import 'pt_member_progress_screen.dart';
import 'staff_availability_manage_screen.dart';
import '../member/member_notifications_screen.dart';
import '../member/pt_messaging_screen.dart';
import '../community/community_hub_screen.dart';

class StaffDashboardScreen extends StatefulWidget {
  const StaffDashboardScreen({super.key, required this.role});
  final String role;
  @override
  State<StaffDashboardScreen> createState() => _StaffDashboardScreenState();
}

class _StaffDashboardScreenState extends State<StaffDashboardScreen> {
  late Future<List<Map<String, dynamic>>> _students;
  late Future<List<Map<String, dynamic>>> _programs;
  late Future<Map<String, dynamic>?> _presence;
  bool _presenceBusy = false;

  bool get _isPt => widget.role == 'pt';

  @override
  void initState() {
    super.initState();
    _students = _loadStudents();
    _programs = _loadPrograms();
    _presence = _loadPresence();
  }

  Future<Map<String, dynamic>?> _loadPresence() async {
    if (!_isPt) return null;
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return null;
    return Supabase.instance.client.from('staff_presence')
        .select('id,checked_in_at')
        .eq('staff_id', userId)
        .isFilter('checked_out_at', null)
        .maybeSingle();
  }

  Future<void> _togglePresence(bool currentlyPresent) async {
    setState(() => _presenceBusy = true);
    try {
      await Supabase.instance.client.rpc(currentlyPresent ? 'pt_check_out' : 'pt_check_in');
      if (mounted) {
        setState(() => _presence = _loadPresence());
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(currentlyPresent ? 'Salondan ayrılışın kaydedildi.' : 'Salonda olduğun yöneticiye bildirildi.'),
        ));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Salon durumu kaydedilemedi: $error')),
      );
    } finally {
      if (mounted) setState(() => _presenceBusy = false);
    }
  }

  Future<List<Map<String, dynamic>>> _loadAssignableMembers() async {
    final client = Supabase.instance.client;
    final now = DateTime.now().toUtc().toIso8601String();
    final memberships = await client.from('memberships')
        .select('member_id')
        .eq('status', 'active')
        .lte('starts_at', now)
        .gt('ends_at', now);
    final ids = memberships.map((row) => row['member_id'] as String).toSet().toList();
    if (ids.isEmpty) return [];
    final profiles = await client.from('profiles')
        .select('id,full_name,phone')
        .eq('role', 'member')
        .inFilter('id', ids)
        .order('full_name');
    return List<Map<String, dynamic>>.from(profiles);
  }

  Future<void> _assignOwnMember() async {
    final members = await _loadAssignableMembers();
    if (!mounted) return;
    if (members.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Atanabilecek aktif üyelik bulunamadı.')));
      return;
    }
    String? memberId = members.first['id'] as String;
    final start = DateTime.now();
    DateTime end = start.add(const Duration(days: 30));
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          title: const Text('Kendine danışan ata'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
              value: memberId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Aktif üye'),
              items: members.map((member) => DropdownMenuItem(
                value: member['id'] as String,
                child: Text(member['full_name']?.toString() ?? 'Üye', overflow: TextOverflow.ellipsis),
              )).toList(),
              onChanged: (value) => setDialog(() => memberId = value),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Atama bitiş tarihi'),
              subtitle: Text('${end.day}.${end.month}.${end.year}'),
              trailing: const Icon(Icons.calendar_today_outlined),
              onTap: () async {
                final picked = await showDatePicker(
                  context: dialogContext,
                  initialDate: end,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 730)),
                );
                if (picked != null) setDialog(() => end = picked);
              },
            ),
            const Text('Atama yönetici ekranında da görünecek.', style: TextStyle(fontSize: 12, color: AppTheme.muted)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Danışanı ata')),
          ],
        ),
      ),
    );
    if (ok != true || memberId == null) return;
    try {
      final userId = Supabase.instance.client.auth.currentUser!.id;
      await Supabase.instance.client.from('pt_assignments').upsert({
        'staff_id': userId,
        'member_id': memberId,
        'staff_role': 'pt',
        'active': true,
        'starts_on': DateTime.now().toIso8601String().substring(0, 10),
        'ends_on': end.toIso8601String().substring(0, 10),
      }, onConflict: 'staff_id,member_id,staff_role');
      if (mounted) {
        setState(() { _students = _loadStudents(); _programs = _loadPrograms(); });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Danışan atandı. Yönetici de bu atamayı görebilir.')));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Danışan atanamadı: $error')),
      );
    }
  }

  Future<List<Map<String, dynamic>>> _loadPrograms() async {
    if (!_isPt) return [];
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return [];
    final rows = await client.from('workout_programs')
        .select('id,name,member_id,starts_on,created_at')
        .eq('pt_id', userId)
        .eq('active', true)
        .order('starts_on', ascending: true);
    final programs = List<Map<String, dynamic>>.from(rows);
    if (programs.isEmpty) return [];
    final ids = programs.map((p) => p['member_id'] as String).toSet().toList();
    final profiles = await client.from('profiles')
        .select('id,full_name')
        .inFilter('id', ids);
    final names = {for (final p in profiles) p['id'] as String: p['full_name']};
    return programs.map((p) => {...p, 'member_name': names[p['member_id']] ?? 'Danışan'}).toList();
  }

  Future<List<Map<String, dynamic>>> _loadStudents() async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return [];
    // Fetch active assignments first, then apply date validity locally.
    // This avoids PostgREST OR-filter parsing differences for nullable ends_on.
    // Assignment dates are gym-local calendar dates; do not shift them to UTC.
    final localNow = DateTime.now();
    final today = '${localNow.year.toString().padLeft(4, '0')}-${localNow.month.toString().padLeft(2, '0')}-${localNow.day.toString().padLeft(2, '0')}';
    final assignments = await client.from('pt_assignments')
        .select('member_id,starts_on,ends_on')
        .eq('staff_id', userId)
        .eq('staff_role', widget.role)
        .eq('active', true);
    final ids = assignments
        .where((row) {
          final startsOn = row['starts_on']?.toString();
          final endsOn = row['ends_on']?.toString();
          return startsOn != null &&
              startsOn.compareTo(today) <= 0 &&
              (endsOn == null || endsOn.compareTo(today) >= 0);
        })
        .map((row) => row['member_id'] as String?)
        .whereType<String>()
        .toSet()
        .toList();
    if (ids.isEmpty) return [];
    final profiles = await client.from('profiles')
        .select('id,full_name,phone')
        .inFilter('id', ids)
        .eq('role', 'member')
        .order('full_name');
    return List<Map<String, dynamic>>.from(profiles);
  }

  Widget _dashboardMetric(String label, String value, IconData icon) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .06),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Colors.white12),
    ),
    child: Row(children: [
      Icon(icon, color: AppTheme.lime, size: 19),
      const SizedBox(width: 8),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
        Text(label, style: const TextStyle(color: AppTheme.muted, fontSize: 10)),
      ])),
    ]),
  );

  Widget _shortcut(String title, String detail, IconData icon, VoidCallback onTap) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(17),
    child: Container(
      width: 158,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.panel,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppTheme.surfaceBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: AppTheme.lime, size: 23),
        const SizedBox(height: 12),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(detail, style: const TextStyle(color: AppTheme.muted, fontSize: 11)),
      ]),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Row(children: [const Icon(Icons.bolt, color: AppTheme.lime), const SizedBox(width: 8), Text(_isPt ? 'H2H ANTRENÖR' : 'H2H DİYETİSYEN', style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: .5))]),
      actions: [
        if (_isPt) IconButton(
          tooltip: 'Üye mesajları',
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PtMessagingScreen())),
          icon: const Icon(Icons.chat_bubble_outline),
        ),
        IconButton(
        tooltip: 'Çıkış yap',
        onPressed: () => Supabase.instance.client.auth.signOut(),
        icon: const Icon(Icons.logout),
      )],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _students,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.panel,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.surfaceBorder),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.fitness_center, color: AppTheme.lime, size: 32),
                const SizedBox(height: 12),
                const Text('ANTRENÖR PANELİ', style: TextStyle(
                  color: AppTheme.lime, fontSize: 11, fontWeight: FontWeight.w900,
                  letterSpacing: 1.3)),
                const SizedBox(height: 8),
                const Text('Çalışma alanın hazır',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                const Text('Danışan listesi şu anda alınamadı. Randevularına ve mesajlarına erişebilir, paneli yeniden deneyebilirsin.',
                  style: TextStyle(color: AppTheme.muted, height: 1.45)),
                const SizedBox(height: 12),
                Text('Teknik bilgi: ${snapshot.error}',
                  style: const TextStyle(color: AppTheme.muted, fontSize: 11)),
                const SizedBox(height: 14),
                SizedBox(width: double.infinity, child: FilledButton.icon(
                  onPressed: () => setState(() {
                    _students = _loadStudents();
                    _programs = _loadPrograms();
                    _presence = _loadPresence();
                  }),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Danışanları yeniden yükle'),
                )),
              ]),
            ),
            const SizedBox(height: 14),
            if (_isPt) Wrap(spacing: 10, runSpacing: 10, children: [
              _shortcut('Takvimim', 'Seans ve randevular', Icons.calendar_month_outlined,
                () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PtAppointmentsScreen()))),
              _shortcut('Mesajlar', 'Danışanlarınla iletişim', Icons.chat_bubble_outline,
                () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PtMessagingScreen()))),
            ]),
            _shortcut('Etkinlikler', 'Salon etkinlikleri', Icons.event_outlined,
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CommunityHubScreen()))),
            _shortcut('Bildirimler', 'Yeni duyurular', Icons.notifications_outlined,
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationInboxScreen()))),
          ],
        );
        final students = snapshot.data ?? [];
        return ListView(padding: const EdgeInsets.fromLTRB(18, 16, 18, 28), children: [
          Container(
            padding: const EdgeInsets.all(19),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF292929), AppTheme.navy],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppTheme.lime.withValues(alpha: .22)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_isPt ? 'PT • ANTRENÖR PANELİ' : 'DİYETİSYEN • UZMAN PANELİ',
                style: const TextStyle(color: AppTheme.lime, fontSize: 10,
                  fontWeight: FontWeight.w900, letterSpacing: 1.4)),
              const SizedBox(height: 9),
              Text(_isPt ? 'Danışanlarını ve programlarını yönet.' : 'Danışanlarının beslenme sürecini yönet.',
                style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
              const SizedBox(height: 7),
              const Text('Günlük çalışmalarına buradan hızlıca ulaşabilirsin.',
                style: TextStyle(color: AppTheme.muted, height: 1.4)),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(child: _dashboardMetric('Aktif danışan', '${students.length}', Icons.people_alt_outlined)),
                const SizedBox(width: 10),
                Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: _programs,
                  builder: (context, state) => _dashboardMetric(
                    _isPt ? 'Aktif program' : 'Danışan',
                    _isPt ? '${state.data?.length ?? 0}' : '${students.length}',
                    Icons.event_note_outlined,
                  ),
                )),
              ]),
            ]),
          ),
          const SizedBox(height: 20),
          const Text('HIZLI ERİŞİM', style: TextStyle(
            color: AppTheme.muted, fontSize: 10, fontWeight: FontWeight.w900,
            letterSpacing: 1.4)),
          const SizedBox(height: 10),
          Wrap(spacing: 10, runSpacing: 10, children: [
            if (_isPt) _shortcut('Takvimim', 'Seans ve randevular', Icons.calendar_month_outlined,
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PtAppointmentsScreen()))),
            if (_isPt) _shortcut('Mesajlar', 'Danışanlarınla iletişim', Icons.chat_bubble_outline,
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PtMessagingScreen()))),
            if (!_isPt) _shortcut('Müsaitlik', 'Çalışma saatlerini düzenle', Icons.schedule_outlined,
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StaffAvailabilityManageScreen()))),
            _shortcut('Etkinlikler', 'Salon etkinlikleri ve katılım', Icons.event_outlined,
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CommunityHubScreen()))),
            _shortcut('Bildirimler', 'Yeni duyuruları görüntüle', Icons.notifications_outlined,
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationInboxScreen()))),
          ]),
          const SizedBox(height: 18),
          if (_isPt) ...[
            const SizedBox(height: 14),
            FutureBuilder<Map<String, dynamic>?>(
              future: _presence,
              builder: (context, presence) {
                final isPresent = presence.data != null;
                final checkedIn = DateTime.tryParse(presence.data?['checked_in_at']?.toString() ?? '')?.toLocal();
                final timeLabel = checkedIn == null ? '' : 'Giriş: ${checkedIn.hour.toString().padLeft(2, '0')}:${checkedIn.minute.toString().padLeft(2, '0')}';
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      Icon(isPresent ? Icons.check_circle : Icons.location_on_outlined,
                        color: isPresent ? AppTheme.lime : AppTheme.muted, size: 28),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(isPresent ? 'Salondasın' : 'Salon durumun', style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text(presence.connectionState == ConnectionState.waiting ? 'Durum kontrol ediliyor…' : isPresent ? 'Yönetici salonda olduğunu görebilir. $timeLabel' : 'Salona geldiğinde durumunu bildir.', style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
                      ])),
                      FilledButton(
                        onPressed: _presenceBusy || presence.connectionState == ConnectionState.waiting ? null : () => _togglePresence(isPresent),
                        child: _presenceBusy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : Text(isPresent ? 'Salondan Ayrıldım' : 'Buradayım'),
                      ),
                    ]),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerLeft, child: OutlinedButton.icon(
              onPressed: () => _assignOwnMember(),
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Kendime danışan ata'),
            )),
          ],
          if (students.isEmpty) Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [
                  Icon(Icons.person_add_alt_1, color: AppTheme.lime, size: 24),
                  SizedBox(width: 9),
                  Expanded(child: Text('Danışan listen henüz boş',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900))),
                ]),
                const SizedBox(height: 8),
                const Text('Aktif üyeler arasından danışan atadığında kişisel programları, gelişim kayıtları ve antrenman geçmişleri bu panelde görünecek.',
                  style: TextStyle(color: AppTheme.muted, height: 1.45)),
                if (_isPt) ...[
                  const SizedBox(height: 13),
                  SizedBox(width: double.infinity, child: FilledButton.icon(
                    onPressed: _assignOwnMember,
                    icon: const Icon(Icons.person_add_alt_1),
                    label: const Text('İlk danışanını ata'),
                  )),
                ],
              ]),
            ),
          ),
          const SizedBox(height: 18),
          if (_isPt) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Aktif antrenman programların', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  FutureBuilder<List<Map<String, dynamic>>>(
                    future: _programs,
                    builder: (context, programs) {
                      if (programs.connectionState != ConnectionState.done) return const LinearProgressIndicator();
                      if (programs.hasError) return const Text('Program özeti yüklenemedi.');
                      final rows = programs.data ?? [];
                      if (rows.isEmpty) return const Text('Henüz aktif program yok. Danışan listesinden yeni program oluşturabilirsin.');
                      return Column(children: rows.map((p) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.event_note, color: AppTheme.lime),
                        title: Text(p['name']?.toString() ?? 'Antrenman programı'),
                        subtitle: Text('${p['member_name']} • Başlangıç: ${p['starts_on'] ?? '—'}'),
                      )).toList());
                    },
                  ),
                ]),
              ),
            ),
            Card(child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Birebir antrenman programı', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 6),
                const Text('Her danışan için ayrı günler ve egzersizler belirle. Program yalnızca seçtiğin üyeye atanır. Hazır program paylaşımı yoktur.'),
                const SizedBox(height: 12),
                ...students.map((student) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(backgroundColor: AppTheme.lime.withValues(alpha: .13), child: const Icon(Icons.person, color: AppTheme.lime)),
                  title: Text(student['full_name'] as String? ?? 'Danışan'),
                  subtitle: const Text('Kişiye özel program oluştur'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
                      builder: (_) => PtProgramEditorScreen(
                        memberId: student['id'] as String,
                        memberName: student['full_name'] as String? ?? 'Danışan',
                      ),
                    ));
                    if (changed == true && mounted) setState(() { _students = _loadStudents(); _programs = _loadPrograms(); });
                  },
                )),
              ]),
            )),
            const Divider(height: 28),
          ],
          ...students.map((student) => Card(
            child: ExpansionTile(
              leading: CircleAvatar(backgroundColor: AppTheme.lime.withValues(alpha: .13), child: const Icon(Icons.person, color: AppTheme.lime)),
              title: Text(student['full_name'] as String? ?? 'Üye'),
              subtitle: Text(student['phone'] as String? ?? 'Telefon bilgisi yok'),
              children: [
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
    bottomNavigationBar: RoleNavigationBar(
      currentIndex: 0,
      destinations: const [
        NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Panel'),
        NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Takvim'),
        NavigationDestination(icon: Icon(Icons.notifications_outlined), selectedIcon: Icon(Icons.notifications), label: 'Bildirimler'),
      ],
      onSelected: (index) {
        final page = index == 1
          ? (_isPt ? const PtAppointmentsScreen() : const StaffAvailabilityManageScreen())
          : index == 2 ? const NotificationInboxScreen() : null;
        if (page != null) Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
      },
    ),
  );
}
