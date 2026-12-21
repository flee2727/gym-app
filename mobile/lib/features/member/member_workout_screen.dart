import '../../core/widgets/mix4_ui.dart';
import '../../core/widgets/settled_dialog.dart';
import 'program_period.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MemberWorkoutScreen extends StatefulWidget {
  const MemberWorkoutScreen({super.key});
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
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    final programs = await client
        .from('workout_programs')
        .select('id,name,starts_on,active,created_at')
        .eq('member_id', uid)
        .eq('active', true)
        .order('created_at', ascending: false);
    final result = <Map<String, dynamic>>[];
    for (final p in programs) {
      final days = await client
          .from('workout_days')
          .select(
              'id,title,day_number,workout_items(id,exercise_id,target_sets,target_reps,target_weight,notes,exercises(name,muscle_group))')
          .eq('program_id', p['id'])
          .order('day_number');
      result.add({...p, 'days': days});
    }
    return result;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: const Row(children: [
              Icon(Icons.bolt, color: AppTheme.lime),
              SizedBox(width: 8),
              Text('ANTRENMANIM',
                  style:
                      TextStyle(fontWeight: FontWeight.w900, letterSpacing: .6))
            ]),
            actions: [
              IconButton(
                  onPressed: () => setState(() => _programs = _loadPrograms()),
                  icon: const Icon(Icons.refresh))
            ]),
        body: FutureBuilder<List<Map<String, dynamic>>>(
            future: _programs,
            builder: (context, s) {
              if (s.connectionState != ConnectionState.done)
                return const Center(child: CircularProgressIndicator());
              if (s.hasError)
                return const Center(child: Text('Programlar yüklenemedi.'));
              final programs = s.data ?? [];
              if (programs.isEmpty)
                return const Center(
                    child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                            'Henüz aktif antrenman programın yok. PT eğitmenin program atadığında burada görünecek.')));
              return ListView(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
                  children: [
                    const Text('PROGRAMLARIN',
                        style: TextStyle(
                            color: AppTheme.lime,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.5,
                            fontSize: 11)),
                    const SizedBox(height: 10),
                    for (final program in programs)
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.fitness_center,
                              color: AppTheme.lime),
                          title: Text(program['name'] as String),
                          subtitle: Text(programPeriodLabel(program) ??
                              programPeriodStatus(program)),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => Navigator.of(context)
                              .push(MaterialPageRoute<void>(
                            builder: (_) =>
                                WorkoutProgramScreen(program: program),
                          )),
                        ),
                      ),
                  ]);
            }),
      );
}

class WorkoutProgramScreen extends StatefulWidget {
  const WorkoutProgramScreen({super.key, required this.program, this.loadSets, this.saveSet});

  final Future<Map<String, int>> Function()? loadSets;
  final Future<void> Function(Map<String, dynamic> item, int reps, double weight)? saveSet;

  final Map<String, dynamic> program;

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
        trailing: IconButton(
          onPressed: _saving ? null : () => _logSet(item),
          tooltip: 'Set kaydet',
          icon: const Icon(Icons.add_task, color: AppTheme.lime),
        ),
      ),
    );
  }
}
