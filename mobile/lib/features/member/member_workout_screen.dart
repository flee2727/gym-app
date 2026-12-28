import '../../core/widgets/app_motion.dart';
import '../../core/widgets/mix4_ui.dart';
import '../../core/widgets/settled_dialog.dart';
import '../../core/widgets/success_feedback.dart';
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
        appBar: memberSectionAppBar('H2H FITNESS', _refresh),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _programs,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const MotionSkeleton(
                  label: 'Antrenman programları yükleniyor', rows: 3);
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
            final heroIndex = current.indexWhere(
              (program) => programPeriodStatus(program, now: now) == 'Aktif',
            );
            if (heroIndex > 0) {
              current.insert(0, current.removeAt(heroIndex));
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: MotionReveal(
                      child: Text(
                    'Antrenmanım',
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                          fontFamily: 'BarlowCondensed',
                          fontSize: 44,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.accent,
                        ),
                  )),
                ),
                const SizedBox(height: 12),
                if (current.isEmpty)
                  const MemberPanel(
                      child: Text('Henüz aktif antrenman programın yok.')),
                for (final (index, program) in current.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: MotionReveal(
                      key: ValueKey(program['id'] ?? program),
                      order: index,
                      child: _ProgramCard(
                        program: program,
                        now: now,
                        featured: index == 0 && heroIndex >= 0,
                        onView: () => _view(program,
                            readOnly: programPeriodStatus(program, now: now) !=
                                'Aktif'),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                MemberPanel(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: const Icon(Icons.event_available_outlined,
                        color: AppTheme.accent),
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

class MemberTrainingHero extends StatelessWidget {
  const MemberTrainingHero({
    super.key,
    required this.title,
    this.subtitle,
    this.onTap,
    this.image = 'assets/branding/workout_editorial.webp',
  });

  final String title;
  final String? subtitle;
  final String image;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final artwork = _layout(context);
    final open = onTap;
    if (open == null) return artwork;
    const radius = BorderRadius.all(Radius.circular(20));
    return MotionPress(
        child: MergeSemantics(
      child: Container(
        foregroundDecoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: AppTheme.line),
        ),
        child: Stack(children: [
          artwork,
          Positioned.fill(
            child: Material(
              color: Colors.transparent,
              borderRadius: radius,
              clipBehavior: Clip.antiAlias,
              child: InkWell(onTap: open),
            ),
          ),
        ]),
      ),
    ));
  }

  Widget _layout(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final largeText = MediaQuery.textScalerOf(context).scale(16) > 20;
          final normalSplit = onTap == null ? .56 : .61;
          final split = largeText ? .68 : normalSplit;
          final artwork = Image.asset(
            image,
            fit: BoxFit.cover,
            alignment: Alignment.centerRight,
            excludeFromSemantics: true,
            errorBuilder: (_, __, ___) =>
                const ColoredBox(color: AppTheme.sage),
          );
          final copy = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: AppTheme.ink,
                      fontSize: onTap == null ? null : 22,
                      fontWeight: FontWeight.w800,
                      height: 1.05,
                    ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      subtitle!,
                      style: TextStyle(
                        color: onTap == null ? AppTheme.muted : AppTheme.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (onTap != null)
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 17,
                        color: AppTheme.accent,
                      ),
                  ],
                ),
              ],
            ],
          );
          if (largeText && constraints.maxWidth < 340) {
            return ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: ColoredBox(
                color: AppTheme.panel,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: 74, child: artwork),
                    Padding(padding: const EdgeInsets.all(16), child: copy),
                  ],
                ),
              ),
            );
          }
          return ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              children: [
                const Positioned.fill(
                  child: ColoredBox(color: AppTheme.sage),
                ),
                Positioned.fill(
                  left: constraints.maxWidth * (split - .05),
                  child: artwork,
                ),
                Positioned.fill(
                  child: CustomPaint(painter: _TrainingHeroStripe(split)),
                ),
                Container(
                  width: double.infinity,
                  constraints:
                      BoxConstraints(minHeight: onTap == null ? 134 : 148),
                  padding: EdgeInsets.fromLTRB(
                    16,
                    20,
                    constraints.maxWidth * (1 - split),
                    20,
                  ),
                  alignment: Alignment.centerLeft,
                  child: copy,
                ),
              ],
            ),
          );
        },
      );
}

class _TrainingHeroStripe extends CustomPainter {
  const _TrainingHeroStripe(this.split);

  final double split;

  @override
  void paint(Canvas canvas, Size size) {
    final left = size.width * (split + .03);
    final right = size.width * (split + .16);
    final paint = Paint()..color = AppTheme.accent;
    canvas.drawPath(
      Path()
        ..lineTo(right + size.width * .07, 0)
        ..lineTo(left + size.width * .07, size.height)
        ..lineTo(0, size.height)
        ..close(),
      paint,
    );
    canvas.drawPath(
      Path()
        ..lineTo(right, 0)
        ..lineTo(left, size.height)
        ..lineTo(0, size.height)
        ..close(),
      paint..color = AppTheme.panel,
    );
  }

  @override
  bool shouldRepaint(_TrainingHeroStripe oldDelegate) =>
      oldDelegate.split != split;
}

class _ProgramCard extends StatelessWidget {
  const _ProgramCard(
      {required this.program,
      required this.now,
      required this.featured,
      required this.onView});

  final Map<String, dynamic> program;
  final DateTime now;
  final bool featured;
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
    final days = (program['days'] as List?) ?? const [];
    final movementCount = days.fold<int>(0, (count, day) {
      final items = (day as Map)['workout_items'] as List?;
      return count + (items?.length ?? 0);
    });
    return MemberPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (featured) ...[
            MemberTrainingHero(
              title: program['name'] as String,
              subtitle: movementCount > 0
                  ? '${days.length} gün · $movementCount hareket'
                  : null,
            ),
            const SizedBox(height: 14),
          ],
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!featured)
                Text.rich(
                    TextSpan(children: [
                      const WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Padding(
                            padding: EdgeInsets.only(right: 8),
                            child: Icon(Icons.fitness_center,
                                color: AppTheme.accent)),
                      ),
                      TextSpan(text: program['name'] as String),
                    ]),
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800)),
              MotionShine(
                  child: MemberStatusPill(active ? 'AKTİF PROGRAM' : 'YAKLAŞAN',
                      filled: active)),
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
          if (active)
            FilledButton.icon(
              onPressed: onView,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Antrenmana başla'),
            )
          else
            OutlinedButton.icon(
              onPressed: onView,
              icon: const Icon(Icons.chevron_right_rounded),
              label: const Text('Antrenmanı Görüntüle'),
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
  final Future<void> Function(
      Map<String, dynamic> item, int reps, double weight)? saveSet;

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
    final rows = await client
        .from('workout_logs')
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

  Future<void> _logSet(Map<String, dynamic> item, int? previousCount) async {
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
          await widget.saveSet!(item, int.parse(reps.text),
              double.parse(weight.text.replaceAll(',', '.')));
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
          final target = (item['target_sets'] as num?)?.toInt();
          showSuccessFeedback(
            context,
            'Set kaydedildi.',
            celebrate: previousCount != null && previousCount + 1 == target,
          );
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
              ListTile(
                  title: const Text('Bugünkü setler yüklenemedi.'),
                  trailing: IconButton(
                      icon: const Icon(Icons.refresh),
                      onPressed: () =>
                          setState(() => _todaySets = _loadTodaySets()))),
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
                _exercise(item,
                    snapshot.hasData ? snapshot.data![item['id']] ?? 0 : null),
            ],
          ],
        ),
      ),
    );
  }

  Widget _exercise(Map<String, dynamic> item, int? count) {
    final exercise = item['exercises'] as Map? ?? {};
    final notes = item['notes'] as String? ?? '';
    final weight = item['target_weight'];
    final target = (item['target_sets'] as num?)?.toInt() ?? 0;
    final progress = !widget.readOnly && count != null && target > 0
        ? (count / target).clamp(0.0, 1.0).toDouble()
        : null;
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        leading: MotionIcon(
          (count ?? 0) > 0 ? Icons.check_circle : Icons.sports_gymnastics,
          color: (count ?? 0) > 0 ? AppTheme.success : AppTheme.accent,
        ),
        title: Text(exercise['name'] as String? ?? 'Egzersiz'),
        subtitle: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text([
              '${item['target_sets']} set × ${item['target_reps']} tekrar',
              if (weight != null) '$weight kg',
              if (notes.isNotEmpty) notes,
            ].join(' · ')),
            if (progress != null) ...[
              const SizedBox(height: 7),
              Text('Bugün $count set · Hedef $target'),
              const SizedBox(height: 5),
              LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                borderRadius: BorderRadius.circular(4),
                color: AppTheme.accent,
                backgroundColor: AppTheme.line,
                semanticsLabel: 'Kaydedilen setler',
              ),
            ],
          ],
        ),
        trailing: widget.readOnly
            ? null
            : IconButton(
                onPressed: _saving ? null : () => _logSet(item, count),
                tooltip: 'Set kaydet',
                icon: const Icon(Icons.add_task, color: AppTheme.accent),
              ),
      ),
    );
  }
}
