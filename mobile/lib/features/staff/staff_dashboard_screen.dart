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

class StaffDashboardScreen extends StatefulWidget {
  const StaffDashboardScreen({super.key, required this.role});
  final String role;
  @override
  State<StaffDashboardScreen> createState() => _StaffDashboardScreenState();
}

class _StaffDashboardScreenState extends State<StaffDashboardScreen> {
  late Future<List<Map<String, dynamic>>> _students;
  late Future<List<Map<String, dynamic>>> _exercises;
  final _programName = TextEditingController();
  final _sets = TextEditingController(text: '3');
  final _reps = TextEditingController(text: '10-12');
  String? _selectedExercise;
  String? _selectedMember;
  bool _saving = false;

  bool get _isPt => widget.role == 'pt';

  @override
  void initState() {
    super.initState();
    _students = _loadStudents();
    _exercises = _loadExercises();
  }

  @override
  void dispose() {
    _programName.dispose();
    _sets.dispose();
    _reps.dispose();
    super.dispose();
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
      .select('id,full_name,phone')
      .inFilter('id', ids)
      .order('full_name');
    return List<Map<String, dynamic>>.from(profiles);
  }

  Future<List<Map<String, dynamic>>> _loadExercises() async {
    final rows = await Supabase.instance.client.from('exercises').select('id,name,muscle_group').order('name');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> _createProgram() async {
    final memberId = _selectedMember;
    if (memberId == null || _programName.text.trim().isEmpty || _selectedExercise == null) return;
    setState(() => _saving = true);
    try {
      final client = Supabase.instance.client;
      final program = await client.from('workout_programs').insert({
        'pt_id': client.auth.currentUser!.id,
        'member_id': memberId,
        'name': _programName.text.trim(),
      }).select('id').single();
      final day = await client.from('workout_days').insert({
        'program_id': program['id'],
        'day_number': 1,
        'title': '1. Gün',
      }).select('id').single();
      await client.from('workout_items').insert({
        'day_id': day['id'],
        'exercise_id': _selectedExercise,
        'target_sets': int.tryParse(_sets.text) ?? 3,
        'target_reps': _reps.text.trim().isEmpty ? '10' : _reps.text.trim(),
      });
      _programName.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Antrenman programı oluşturuldu. Egzersizleri sonraki ekranda ekleyebilirsin.')),
        );
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Program oluşturulamadı. PT atamasını ve veritabanı migration durumunu kontrol et.')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Row(children: [const Icon(Icons.bolt, color: AppTheme.lime), const SizedBox(width: 8), Text(_isPt ? 'H2H ANTRENÖR' : 'H2H DİYETİSYEN', style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: .5))]),
      actions: [
        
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
        if (snapshot.hasError) return const Center(child: Text('Öğrenci listesi yüklenemedi. Atamaları kontrol et.'));
        final students = snapshot.data ?? [];
        if (students.isEmpty) return const Center(child: Text('Henüz sana atanmış öğrenci yok.'));
        return ListView(padding: const EdgeInsets.fromLTRB(18, 16, 18, 28), children: [
          const Text('PROFESYONEL PANEL', style: TextStyle(color: AppTheme.lime, fontWeight: FontWeight.w800, letterSpacing: 1.6, fontSize: 11)),
          const SizedBox(height: 6),
          Text(_isPt ? 'Öğrencilerim' : 'Danışanlarım', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 5),
          Text('${students.length} aktif danışan', style: const TextStyle(color: AppTheme.muted)),
          const SizedBox(height: 18),
          if (_isPt) ...[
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
                    if (changed == true && mounted) setState(() {});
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
