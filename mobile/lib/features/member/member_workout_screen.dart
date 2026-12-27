import '../../core/widgets/mix4_ui.dart';
import '../../core/widgets/settled_dialog.dart';
import 'program_period.dart';
import 'member_screen_ui.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MemberWorkoutScreen extends StatefulWidget {
  const MemberWorkoutScreen(
      {super.key, this.onRequestProgram, this.loadPrograms});

  final VoidCallback? onRequestProgram;
  final Future<List<Map<String, dynamic>>> Function()? loadPrograms;
  @override
  State<MemberWorkoutScreen> createState() => _MemberWorkoutScreenState();
}

class _MemberWorkoutScreenState extends State<MemberWorkoutScreen> {
  late Future<List<Map<String, dynamic>>> _programs;
  @override
  void initState() {
    super.initState();
    _programs = _loadPrograms();
  }

  Future<List<Map<String, dynamic>>> _loadPrograms() async {
    if (widget.loadPrograms != null) return widget.loadPrograms!();
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    return client
        .from('workout_programs')
        .select('id,name,starts_on,active,created_at,workout_days('
            'id,title,day_number,workout_items(id,exercise_id,target_sets,'
            'target_reps,target_weight,notes,exercises(name,muscle_group)))')
        .eq('member_id', uid)
        .order('created_at', ascending: false)
        .order('day_number', referencedTable: 'workout_days')
        .then((rows) => [
              for (final row in rows) {...row, 'days': row['workout_days']},
            ]);
  }

  void _refresh() => setState(() => _programs = _loadPrograms());

  void _view(Map<String, dynamic> program, {required bool readOnly}) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) =>
          WorkoutProgramScreen(program: program, readOnly: readOnly),
    ));
  }

  void _requestProgram() {
    final openMessages = widget.onRequestProgram;
    if (openMessages != null) {
      openMessages();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text(
            'Yeni bir program istemek için Mesajlar sekmesinden PT antrenörünle iletişime geç. PT ataman yoksa salonuna başvur.'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: memberSectionAppBar('ANTRENMANIM', _refresh),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _programs,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                  child: TextButton.icon(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Programlar yüklenemedi. Tekrar dene.'),
              ));
            }
            final now = DateTime.now();
            final current = <Map<String, dynamic>>[];
            final past = <Map<String, dynamic>>[];
            for (final program in snapshot.data ?? []) {
              final isArchived =
                  programPeriodStatus(program, now: now) == 'Arşiv';
              (isArchived ? past : current).add(program);
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              children: [
                const Row(children: [
                  Icon(Icons.fitness_center, color: AppTheme.lime, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                      child: Text('PROGRAMLARIN',
                          style: TextStyle(
                            color: AppTheme.lime,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                          ))),
                ]),
                const SizedBox(height: 14),
                if (current.isEmpty)
                  const MemberPanel(
                      child: Text('Henüz aktif antrenman programın yok.')),
                for (final program in current)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _ProgramCard(
                      program: program,
                      now: now,
                      onView: () => _view(program,
                          readOnly: programPeriodStatus(program, now: now) !=
                              'Aktif'),
                    ),
                  ),
                const SizedBox(height: 8),
                MemberPanel(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: const Icon(Icons.event_available_outlined,
                        color: AppTheme.lime),
                    title: const Text('+ Yeni Program Ekle',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: const Text('Antrenöründen yeni program talep et'),
                    onTap: _requestProgram,
                  ),
                ),
                const SizedBox(height: 24),
                const Text('GEÇMİŞ PROGRAMLAR',
                    style: TextStyle(
                      color: AppTheme.muted,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    )),
                const SizedBox(height: 12),
                if (past.isEmpty)
                  const MemberPanel(
                    padding: EdgeInsets.zero,
                    child: ListTile(
                      leading: Icon(Icons.history),
                      title: Text('Geçmiş programın bulunmuyor.'),
                    ),
                  ),
                for (final program in past)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: MemberPanel(
                      padding: EdgeInsets.zero,
                      child: ListTile(
                        leading: const Icon(Icons.history),
                        title: Text(program['name'] as String),
                        subtitle: Text(programPeriodLabel(program) ?? 'Arşiv'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _view(program, readOnly: true),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      );
}

class _ProgramCard extends StatelessWidget {
  const _ProgramCard(
      {required this.program, required this.now, required this.onView});

  final Map<String, dynamic> program;
  final DateTime now;
  final VoidCallback onView;

  @override
  Widget build(BuildContext context) {
    final active = programPeriodStatus(program, now: now) == 'Aktif';
    final start = DateTime.tryParse(program['starts_on']?.toString() ?? '');
    final end = DateTime.tryParse(monthlyProgramEnd(program) ?? '');
    final duration =
        start != null && end != null ? end.difference(start).inDays + 1 : 0;
    final salonTime = now.toUtc().add(const Duration(hours: 3));
    final today = DateTime.utc(salonTime.year, salonTime.month, salonTime.day);
    final elapsed = start != null && duration > 0
        ? today
            .difference(DateTime.utc(start.year, start.month, start.day))
            .inDays
            .clamp(0, duration)
        : 0;
    return MemberPanel(
      accent: active,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Text.rich(
                  TextSpan(children: [
                    const WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Padding(
                          padding: EdgeInsets.only(right: 8),
                          child:
                              Icon(Icons.fitness_center, color: AppTheme.lime)),
                    ),
                    TextSpan(text: program['name'] as String),
                  ]),
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800)),
              MemberStatusPill(active ? 'AKTİF PROGRAM' : 'YAKLAŞAN',
                  filled: active),
            ],
          ),
          const Divider(height: 28, color: AppTheme.line),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.calendar_today_outlined,
                color: AppTheme.muted, size: 19),
            const SizedBox(width: 8),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(programPeriodLabel(program) ?? 'Antrenman programı',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  if (duration > 0)
                    Text(
                        '$duration günlük plan · ${active ? 'Devam ediyor' : 'Başlayacak'}',
                        style: const TextStyle(color: AppTheme.muted)),
                ])),
          ]),
          if (active && duration > 0) ...[
            const SizedBox(height: 14),
            LinearProgressIndicator(
              value: elapsed / duration,
              minHeight: 7,
              borderRadius: BorderRadius.circular(8),
              backgroundColor: AppTheme.line,
              semanticsLabel: 'Geçen program süresi',
            ),
            const SizedBox(height: 6),
            Text(
                '${elapsed ~/ 7 + 1}. hafta · Sürenin %${(elapsed * 100 / duration).round()} geçti',
                style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
          ],
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: onView,
            child: const Row(children: [
              Expanded(child: Text('Antrenmanı Görüntüle')),
              Icon(Icons.chevron_right_rounded),
            ]),
          ),
        ],
      ),
    );
  }
}

class WorkoutProgramScreen extends StatefulWidget {
  const WorkoutProgramScreen({
    super.key,
    required this.program,
    this.loadSets,
    this.saveSet,
    this.readOnly = false,
  });

  final Future<Map<String, int>> Function()? loadSets;
  final Future<void> Function(Map<String, dynamic> item, int reps, double weight)? saveSet;

  final Map<String, dynamic> program;
  final bool readOnly;

  @override
  State<WorkoutProgramScreen> createState() => _WorkoutProgramScreenState();
}

class _WorkoutProgramScreenState extends State<WorkoutProgramScreen> {
  bool _saving = false;
  late Future<Map<String, int>> _todaySets;

  @override
  void initState() {
    super.initState();
    _todaySets = _loadTodaySets();
  }

  Future<Map<String, int>> _loadTodaySets() async {
    if (widget.readOnly) return {};
    if (widget.loadSets != null) return widget.loadSets!();
    final client = Supabase.instance.client;
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = DateTime(now.year, now.month, now.day + 1);
    final rows = await client.from('workout_logs')
        .select('workout_item_id')
        .eq('member_id', client.auth.currentUser!.id)
        .gte('performed_at', start.toUtc().toIso8601String())
        .lt('performed_at', end.toUtc().toIso8601String());
    final counts = <String, int>{};
    for (final row in rows) {
      final id = row['workout_item_id'] as String?;
      if (id != null) counts[id] = (counts[id] ?? 0) + 1;
    }
    return counts;
  }

  Future<void> _logSet(Map<String, dynamic> item) async {
    final reps = TextEditingController(text: '10');
    final weight = TextEditingController(text: '0');
    final form = GlobalKey<FormState>();
    final ok = await showSettledDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text(
                  '${(item['exercises'] as Map?)?['name'] ?? 'Egzersiz'} kaydı'),
              content: Form(
                  key: form,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    TextFormField(
                        controller: reps,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Tekrar'),
                        validator: (v) => int.tryParse(v ?? '') == null
                            ? 'Geçerli tekrar gir'
                            : null),
                    TextFormField(
                        controller: weight,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration:
                            const InputDecoration(labelText: 'Ağırlık (kg)'),
                        validator: (v) =>
                            double.tryParse((v ?? '').replaceAll(',', '.')) ==
                                    null
                                ? 'Geçerli ağırlık gir'
                                : null),
                  ])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Vazgeç')),
                FilledButton(
                    onPressed: () {
                      if (form.currentState!.validate())
                        Navigator.pop(ctx, true);
                    },
                    child: const Text('Kaydet'))
              ],
            ));
    if (ok == true && mounted) {
      setState(() => _saving = true);
      try {
        if (widget.saveSet != null) {
          await widget.saveSet!(item, int.parse(reps.text), double.parse(weight.text.replaceAll(',', '.')));
        } else {
          final client = Supabase.instance.client;
          final uid = client.auth.currentUser!.id;
          final existing = await client
              .from('workout_logs')
              .select('set_number')
              .eq('member_id', uid)
              .eq('workout_item_id', item['id'])
              .order('set_number', ascending: false)
              .limit(1);
          final next =
              existing.isEmpty ? 1 : (existing.first['set_number'] as int) + 1;
          await client.from('workout_logs').insert({
            'member_id': uid,
            'workout_item_id': item['id'],
            'exercise_id': item['exercise_id'],
            'set_number': next,
            'reps': int.parse(reps.text),
            'weight': double.parse(weight.text.replaceAll(',', '.'))
          });
        }
        if (mounted) {
          setState(() => _todaySets = _loadTodaySets());
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('Set kaydedildi.')));
        }
      } catch (_) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content:
                  Text('Kayıt yapılamadı. Program ve bağlantıyı kontrol et.')));
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    }
    reps.dispose();
    weight.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final program = widget.program;
    final days = List<Map<String, dynamic>>.from(program['days'] as List);
    return Scaffold(
      appBar: mix4AppBar(
        title: program['name'] as String,
        eyebrow: 'ANTRENMAN',
        icon: Icons.fitness_center_rounded,
      ),
      body: FutureBuilder<Map<String, int>>(
        future: _todaySets,
        builder: (context, snapshot) => ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          Mix4PageHeader(
            eyebrow: programPeriodStatus(program).toUpperCase(),
            title: program['name'] as String,
            subtitle: programPeriodLabel(program) ?? 'Antrenman programı',
          ),
          if (snapshot.hasError)
            ListTile(title: const Text('Bugünkü setler yüklenemedi.'), trailing: IconButton(icon: const Icon(Icons.refresh), onPressed: () => setState(() => _todaySets = _loadTodaySets()))),
          if (days.isEmpty)
            const ListTile(
                title: Text('Bu programa henüz egzersiz eklenmedi.')),
          for (final day in days) ...[
            const SizedBox(height: 20),
            Text(
              '${day['day_number']}. gün · ${day['title']}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            for (final item in List<Map<String, dynamic>>.from(
                day['workout_items'] as List))
              _exercise(item, snapshot.data?[item['id']] ?? 0),
          ],
        ],
      ),
      ),
    );
  }

  Widget _exercise(Map<String, dynamic> item, int count) {
    final exercise = item['exercises'] as Map? ?? {};
    final notes = item['notes'] as String? ?? '';
    final weight = item['target_weight'];
    return Card(
      child: ListTile(
        leading: Icon(count > 0 ? Icons.check_circle : Icons.sports_gymnastics,
            color: count > 0 ? Colors.green : AppTheme.lime),
        title: Text(exercise['name'] as String? ?? 'Egzersiz'),
        subtitle: Text([
          '${item['target_sets']} set × ${item['target_reps']} tekrar',
          if (weight != null) '$weight kg',
          if (notes.isNotEmpty) notes,
          if (count > 0) 'Bugün $count set',
        ].join(' · ')),
        trailing: widget.readOnly ? null : IconButton(
          onPressed: _saving ? null : () => _logSet(item),
          tooltip: 'Set kaydet',
          icon: const Icon(Icons.add_task, color: AppTheme.lime),
        ),
      ),
    );
  }
}
