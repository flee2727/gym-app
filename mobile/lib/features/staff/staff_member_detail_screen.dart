import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/mix4_ui.dart';
import 'member_shared_activity_screen.dart';
import '../member/program_period.dart';
import 'dietitian_plan_editor_screen.dart';
import 'dietitian_plan_history_screen.dart';
import 'pt_member_progress_screen.dart';
import 'pt_program_editor_screen.dart';
import 'weekly_service_plan_screen.dart';

typedef MemberProgramsLoader = Future<List<Map<String, dynamic>>> Function(
    String memberId);
typedef MemberWorkoutLogsLoader = Future<List<Map<String, dynamic>>> Function(
    String memberId);
typedef MemberMealsLoader = Future<List<Map<String, dynamic>>> Function(
    String memberId);
typedef MemberWaterLoader = Future<List<Map<String, dynamic>>> Function(
    String memberId);

/// Shared PT/dietitian detail view for one assigned member.
///
/// The data loaders are injectable so the role-specific sections can be tested
/// without a live Supabase session. Defaults preserve the production queries.
class StaffMemberDetailScreen extends StatefulWidget {
  const StaffMemberDetailScreen({
    super.key,
    required this.memberId,
    required this.memberName,
    required this.isPt,
    this.loadPrograms,
    this.loadWorkoutLogs,
    this.loadMeals,
    this.loadWater,
  });

  final String memberId;
  final String memberName;
  final bool isPt;
  final MemberProgramsLoader? loadPrograms;
  final MemberWorkoutLogsLoader? loadWorkoutLogs;
  final MemberMealsLoader? loadMeals;
  final MemberWaterLoader? loadWater;

  @override
  State<StaffMemberDetailScreen> createState() =>
      _StaffMemberDetailScreenState();
}

class _StaffMemberDetailScreenState extends State<StaffMemberDetailScreen> {
  late Future<List<Map<String, dynamic>>> _programs;
  late Future<List<Map<String, dynamic>>> _workoutLogs;
  late Future<List<Map<String, dynamic>>> _meals;
  late Future<List<Map<String, dynamic>>> _water;
  bool _programsExpanded = false;
  bool _workoutLogsExpanded = false;
  bool _mealsExpanded = false;
  bool _waterExpanded = false;

  SupabaseClient get _client => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _programs = widget.isPt ? _loadPrograms() : Future.value(const []);
    _workoutLogs = widget.isPt ? _loadWorkoutLogs() : Future.value(const []);
    _meals = widget.isPt ? Future.value(const []) : _loadMeals();
    _water = widget.isPt ? Future.value(const []) : _loadWater();
  }

  Future<List<Map<String, dynamic>>> _loadPrograms() {
    final loader = widget.loadPrograms;
    if (loader != null) return loader(widget.memberId);
    return _client
        .from('workout_programs')
        .select('id,name,active,created_at,starts_on')
        .eq('member_id', widget.memberId)
        .order('created_at', ascending: false)
        .then((rows) => List<Map<String, dynamic>>.from(rows));
  }

  Future<List<Map<String, dynamic>>> _loadWorkoutLogs() {
    final loader = widget.loadWorkoutLogs;
    if (loader != null) return loader(widget.memberId);
    return _client
        .from('workout_logs')
        .select('performed_at,set_number,reps,weight,exercises(name)')
        .eq('member_id', widget.memberId)
        .order('performed_at', ascending: false)
        .limit(30)
        .then((rows) => List<Map<String, dynamic>>.from(rows));
  }

  Future<List<Map<String, dynamic>>> _loadMeals() {
    final loader = widget.loadMeals;
    if (loader != null) return loader(widget.memberId);
    return _client
        .from('meals')
        .select('id,meal_type,description,eaten_at')
        .eq('member_id', widget.memberId)
        .order('eaten_at', ascending: false)
        .limit(20)
        .then((rows) => List<Map<String, dynamic>>.from(rows));
  }

  Future<List<Map<String, dynamic>>> _loadWater() {
    final loader = widget.loadWater;
    if (loader != null) return loader(widget.memberId);
    return _client
        .from('water_logs')
        .select('amount_ml,logged_at')
        .eq('member_id', widget.memberId)
        .order('logged_at', ascending: false)
        .limit(12)
        .then((rows) => List<Map<String, dynamic>>.from(rows));
  }

  void _reloadPrograms() {
    setState(() {
      _programs = _loadPrograms();
      _programsExpanded = true;
    });
  }

  void _reloadWorkoutLogs() =>
      setState(() => _workoutLogs = _loadWorkoutLogs());

  void _reloadMeals() => setState(() => _meals = _loadMeals());

  void _reloadWater() => setState(() => _water = _loadWater());

  Future<void> _openProgramEditor() async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => PtProgramEditorScreen(
        memberId: widget.memberId,
        memberName: widget.memberName,
      ),
    ));
    if (changed == true && mounted) _reloadPrograms();
  }

  Future<void> _editNutritionRules() async {
    final calories = TextEditingController();
    final restrictions = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${widget.memberName} için beslenme hedefi'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: calories,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
                labelText: 'Günlük hedef kalori (isteğe bağlı)'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: restrictions,
            maxLines: 3,
            decoration: const InputDecoration(
                labelText: 'Beslenme notları / kısıtlamalar'),
          ),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Vazgeç')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Kaydet')),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        final client = _client;
        await client.from('ai_rules').upsert({
          'staff_id': client.auth.currentUser!.id,
          'member_id': widget.memberId,
          'target_calories': int.tryParse(calories.text),
          'restrictions': restrictions.text.trim(),
          'comment_tone': 'supportive',
        }, onConflict: 'staff_id,member_id');
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Beslenme hedefleri kaydedildi.')),
        );
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'Hedef kaydedilemedi. Diyetisyen atamasını kontrol et.')),
        );
      }
    }
    calories.dispose();
    restrictions.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: mix4AppBar(
          title: widget.memberName,
          eyebrow: widget.isPt ? 'PT · DANIŞAN' : 'DİYETİSYEN · DANIŞAN',
          icon: widget.isPt
              ? Icons.fitness_center_rounded
              : Icons.restaurant_menu_rounded,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Mix4PageHeader(
                    eyebrow: 'DANIŞAN',
                    title: widget.memberName,
                    subtitle: widget.isPt
                        ? 'Programları, gelişimi ve paylaşılan aktiviteleri yönet.'
                        : 'Beslenme planlarını, hedeflerini ve öğün kayıtlarını yönet.',
                    trailing: Mix4Badge(
                        label: widget.isPt ? 'PT DANIŞANI' : 'DİYET DANIŞANI'),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              if (widget.isPt)
                ..._ptSections(context)
              else
                ..._dietitianSections(context),
            ],
          ),
        ),
      );

  List<Widget> _ptSections(BuildContext context) => [
        _ActionSectionCard(
          icon: Icons.edit_note_rounded,
          title: 'Kişiye özel program oluştur',
          subtitle: 'Danışana özel antrenman programı hazırla.',
          onTap: _openProgramEditor,
        ),
        _programCard(context),
        _ActionSectionCard(
          icon: Icons.insights_rounded,
          title: 'Gelişim ve ölçüm takibi',
          subtitle:
              'Ölçümler, kilo trendi ve performans. Sağlık verisi rızası gerekir.',
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => PtMemberProgressScreen(
              memberId: widget.memberId,
              memberName: widget.memberName,
            ),
          )),
        ),
        _ActionSectionCard(
          icon: Icons.calendar_view_week_rounded,
          title: 'Haftalık hizmet planı',
          subtitle: 'Haftalık görüşme ve hizmet saatlerini planla.',
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => WeeklyServicePlanScreen(
              memberId: widget.memberId,
              memberName: widget.memberName,
              canEdit: true,
            ),
          )),
        ),
        _ActionSectionCard(
          icon: Icons.directions_walk_rounded,
          title: 'Paylaşılan aktivite',
          subtitle: 'Yalnızca açık izinle paylaşılan günlük aktiviteler.',
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => MemberSharedActivityScreen(
              memberId: widget.memberId,
              memberName: widget.memberName,
            ),
          )),
        ),
        _workoutLogsCard(context),
      ];

  List<Widget> _dietitianSections(BuildContext context) => [
        _ActionSectionCard(
          icon: Icons.restaurant_menu_rounded,
          title: 'Kişiye özel beslenme planı oluştur',
          subtitle: 'Danışana özel öğün ve makro planı hazırla.',
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => DietitianPlanEditorScreen(
              memberId: widget.memberId,
              memberName: widget.memberName,
            ),
          )),
        ),
        _ActionSectionCard(
          icon: Icons.history_rounded,
          title: 'Beslenme planı geçmişi',
          subtitle: 'Önceki planları incele ve karşılaştır.',
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => DietitianPlanHistoryScreen(
              memberId: widget.memberId,
              memberName: widget.memberName,
            ),
          )),
        ),
        _ActionSectionCard(
          icon: Icons.tune_rounded,
          title: 'Beslenme hedeflerini düzenle',
          subtitle: 'Kalori hedefi ve beslenme kısıtlarını güncelle.',
          onTap: _editNutritionRules,
        ),
        _mealsCard(context),
        _waterCard(context),
      ];

  Widget _programCard(BuildContext context) =>
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _programs,
        builder: (context, snapshot) {
          final rows = snapshot.data ?? const <Map<String, dynamic>>[];
          final active = rows.where((row) => row['active'] == true).toList();
          final activeProgram = active.isEmpty ? null : active.first;
          final loading = snapshot.connectionState != ConnectionState.done;
          final subtitle = loading
              ? 'Programlar yükleniyor…'
              : snapshot.hasError
                  ? 'Programlar yüklenemedi.'
                  : rows.isEmpty
                      ? 'Henüz program oluşturulmamış.'
                      : activeProgram == null
                          ? 'Aktif program yok · ${rows.length} program'
                          : '${activeProgram['name']} · ${programPeriodStatus(activeProgram)}';
          return _ExpandableSectionCard(
            icon: Icons.fitness_center_rounded,
            title: 'Aktif program',
            subtitle: subtitle,
            expanded: _programsExpanded,
            onToggle: () =>
                setState(() => _programsExpanded = !_programsExpanded),
            child: _programRows(context, snapshot),
          );
        },
      );

  Widget _programRows(BuildContext context,
      AsyncSnapshot<List<Map<String, dynamic>>> snapshot) {
    if (snapshot.connectionState != ConnectionState.done) {
      return const LinearProgressIndicator(minHeight: 3);
    }
    if (snapshot.hasError) {
      return _RetryRow(
          message: 'Programlar yüklenemedi.', onRetry: _reloadPrograms);
    }
    final rows = snapshot.data ?? const <Map<String, dynamic>>[];
    if (rows.isEmpty) {
      return const Text('Henüz program oluşturulmamış.',
          style: TextStyle(color: AppTheme.muted, fontSize: 12));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final program in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Icon(
                  program['active'] == true
                      ? Icons.play_circle_fill_rounded
                      : Icons.pause_circle_outline_rounded,
                  color: program['active'] == true
                      ? AppTheme.lime
                      : AppTheme.muted,
                  size: 20,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        program['name']?.toString() ?? 'Program',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 12.5),
                      ),
                      Text(
                        programPeriodLabel(program) ??
                            programPeriodStatus(program),
                        style: const TextStyle(
                            color: AppTheme.muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Mix4Badge(
                  label: program['active'] == true ? 'AKTİF' : 'PASİF',
                  color: program['active'] == true
                      ? AppTheme.lime
                      : AppTheme.muted,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _workoutLogsCard(BuildContext context) =>
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _workoutLogs,
        builder: (context, snapshot) {
          final rows = snapshot.data ?? const <Map<String, dynamic>>[];
          final loading = snapshot.connectionState != ConnectionState.done;
          final subtitle = loading
              ? 'Antrenman kayıtları yükleniyor…'
              : snapshot.hasError
                  ? 'Antrenman kayıtları yüklenemedi.'
                  : rows.isEmpty
                      ? 'Henüz antrenman kaydı yok.'
                      : '${rows.length} kayıt · Son ${_formatDay(rows.first['performed_at'])}';
          return _ExpandableSectionCard(
            icon: Icons.history_rounded,
            title: 'Son antrenman kayıtları',
            subtitle: subtitle,
            expanded: _workoutLogsExpanded,
            onToggle: () =>
                setState(() => _workoutLogsExpanded = !_workoutLogsExpanded),
            child: _workoutLogRows(snapshot),
          );
        },
      );

  Widget _workoutLogRows(AsyncSnapshot<List<Map<String, dynamic>>> snapshot) {
    if (snapshot.connectionState != ConnectionState.done) {
      return const LinearProgressIndicator(minHeight: 3);
    }
    if (snapshot.hasError) {
      return _RetryRow(
          message: 'Antrenman geçmişi yüklenemedi.',
          onRetry: _reloadWorkoutLogs);
    }
    final rows = snapshot.data ?? const <Map<String, dynamic>>[];
    if (rows.isEmpty) {
      return const Text('Henüz antrenman kaydı yok.',
          style: TextStyle(color: AppTheme.muted, fontSize: 12));
    }
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final row in rows) {
      groups.putIfAbsent(_formatDay(row['performed_at']), () => []).add(row);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final group in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: Row(
              children: [
                const Icon(Icons.calendar_today_rounded,
                    size: 14, color: AppTheme.lime),
                const SizedBox(width: 6),
                Text(
                  group.key,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      color: AppTheme.ink),
                ),
                const SizedBox(width: 8),
                const Expanded(child: Divider(color: AppTheme.line)),
                Text(
                  '${group.value.length} kayıt',
                  style: const TextStyle(color: AppTheme.muted, fontSize: 10),
                ),
              ],
            ),
          ),
          for (final row in group.value) _WorkoutLogRow(row: row),
        ],
      ],
    );
  }

  Widget _mealsCard(BuildContext context) =>
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _meals,
        builder: (context, snapshot) {
          final rows = snapshot.data ?? const <Map<String, dynamic>>[];
          final loading = snapshot.connectionState != ConnectionState.done;
          final subtitle = loading
              ? 'Öğün kayıtları yükleniyor…'
              : snapshot.hasError
                  ? 'Beslenme kayıtları yüklenemedi.'
                  : rows.isEmpty
                      ? 'Henüz öğün kaydı yok.'
                      : '${rows.length} öğün kaydı';
          return _ExpandableSectionCard(
            icon: Icons.restaurant_outlined,
            title: 'Öğün kayıtları',
            subtitle: subtitle,
            expanded: _mealsExpanded,
            onToggle: () => setState(() => _mealsExpanded = !_mealsExpanded),
            child: _mealRows(snapshot),
          );
        },
      );

  Widget _mealRows(AsyncSnapshot<List<Map<String, dynamic>>> snapshot) {
    if (snapshot.connectionState != ConnectionState.done) {
      return const LinearProgressIndicator(minHeight: 3);
    }
    if (snapshot.hasError) {
      return _RetryRow(
          message: 'Beslenme kayıtları yüklenemedi.', onRetry: _reloadMeals);
    }
    final rows = snapshot.data ?? const <Map<String, dynamic>>[];
    if (rows.isEmpty) {
      return const Text('Henüz öğün kaydı yok.',
          style: TextStyle(color: AppTheme.muted, fontSize: 12));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final meal in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                const Icon(Icons.restaurant_rounded,
                    color: AppTheme.lime, size: 19),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        meal['meal_type']?.toString() ?? 'Öğün',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 12.5),
                      ),
                      Text(
                        meal['description']?.toString() ?? '',
                        style: const TextStyle(
                            color: AppTheme.muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _formatDay(meal['eaten_at']),
                  style: const TextStyle(color: AppTheme.muted, fontSize: 10.5),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _waterCard(BuildContext context) =>
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _water,
        builder: (context, snapshot) {
          final rows = snapshot.data ?? const <Map<String, dynamic>>[];
          final total = rows.fold<int>(
              0, (sum, row) => sum + (row['amount_ml'] as int? ?? 0));
          final loading = snapshot.connectionState != ConnectionState.done;
          final subtitle = loading
              ? 'Su kayıtları yükleniyor…'
              : snapshot.hasError
                  ? 'Su kayıtları yüklenemedi.'
                  : rows.isEmpty
                      ? 'Henüz su kaydı yok.'
                      : 'Son ${rows.length} kayıtta $total ml su';
          return _ExpandableSectionCard(
            icon: Icons.water_drop_rounded,
            title: 'Su tüketimi',
            subtitle: subtitle,
            expanded: _waterExpanded,
            onToggle: () => setState(() => _waterExpanded = !_waterExpanded),
            child: _waterRows(snapshot),
          );
        },
      );

  Widget _waterRows(AsyncSnapshot<List<Map<String, dynamic>>> snapshot) {
    if (snapshot.connectionState != ConnectionState.done) {
      return const LinearProgressIndicator(minHeight: 3);
    }
    if (snapshot.hasError) {
      return _RetryRow(
          message: 'Su kayıtları yüklenemedi.', onRetry: _reloadWater);
    }
    final rows = snapshot.data ?? const <Map<String, dynamic>>[];
    if (rows.isEmpty) {
      return const Text('Henüz su kaydı yok.',
          style: TextStyle(color: AppTheme.muted, fontSize: 12));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                const Icon(Icons.water_drop_outlined,
                    color: AppTheme.blue, size: 18),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    '${row['amount_ml'] ?? 0} ml',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 12.5),
                  ),
                ),
                Text(
                  _formatDay(row['logged_at']),
                  style: const TextStyle(color: AppTheme.muted, fontSize: 10.5),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ActionSectionCard extends StatelessWidget {
  const _ActionSectionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: _SectionCardHeader(
            icon: icon,
            title: title,
            subtitle: subtitle,
            trailing:
                const Icon(Icons.chevron_right_rounded, color: AppTheme.muted),
          ),
        ),
      );
}

class _ExpandableSectionCard extends StatelessWidget {
  const _ExpandableSectionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.expanded,
    required this.onToggle,
    required this.child,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool expanded;
  final VoidCallback onToggle;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: onToggle,
              child: _SectionCardHeader(
                icon: icon,
                title: title,
                subtitle: subtitle,
                trailing: AnimatedRotation(
                  turns: expanded ? .5 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: const Icon(Icons.expand_more_rounded,
                      color: AppTheme.muted),
                ),
              ),
            ),
            if (expanded) ...[
              const Divider(height: 1, color: AppTheme.line),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                child: child,
              ),
            ],
          ],
        ),
      );
}

class _SectionCardHeader extends StatelessWidget {
  const _SectionCardHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Row(
          children: [
            Mix4IconBadge(icon: icon, size: 44),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                        color: AppTheme.muted, fontSize: 11.5, height: 1.35),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              trailing!,
            ],
          ],
        ),
      );
}

class _RetryRow extends StatelessWidget {
  const _RetryRow({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Text(message,
                style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
          ),
          TextButton(onPressed: onRetry, child: const Text('Tekrar dene')),
        ],
      );
}

class _WorkoutLogRow extends StatelessWidget {
  const _WorkoutLogRow({required this.row});

  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final exercise = row['exercises'] as Map? ?? const {};
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          const Icon(Icons.fitness_center_rounded,
              color: AppTheme.lime, size: 18),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  exercise['name']?.toString() ?? 'Egzersiz',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
                Text(
                  '${row['reps'] ?? '—'} tekrar • ${_formatWeight(row['weight'])} kg • Set ${row['set_number'] ?? '—'}',
                  style: const TextStyle(color: AppTheme.muted, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _formatTime(row['performed_at']),
            style: const TextStyle(
                color: AppTheme.muted,
                fontSize: 10.5,
                fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

const _monthNames = [
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık',
];

String _formatDay(Object? raw) {
  final date = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
  if (date == null) return 'Tarih yok';
  return '${date.day} ${_monthNames[date.month - 1]} ${date.year}';
}

String _formatTime(Object? raw) {
  final date = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
  if (date == null) return '';
  return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}

String _formatWeight(Object? raw) {
  if (raw == null) return '—';
  final value = raw is num ? raw.toDouble() : double.tryParse(raw.toString());
  if (value == null) return raw.toString();
  return value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);
}
