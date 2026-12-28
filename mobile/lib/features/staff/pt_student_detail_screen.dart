import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../member/pt_messaging_screen.dart';
import '../member/program_period.dart';
import 'member_shared_activity_screen.dart';
import 'pt_member_progress_screen.dart';
import 'pt_body_composition_screen.dart';
import 'pt_program_editor_screen.dart';
import 'weekly_service_plan_screen.dart';

class PtStudentDetailScreen extends StatefulWidget {
  const PtStudentDetailScreen({
    super.key,
    required this.memberId,
    required this.memberName,
    this.loadActiveProgram,
    this.loadRecentWorkouts,
  });

  final String memberId;
  final String memberName;
  final Future<String?> Function()? loadActiveProgram;
  final Future<List<Map<String, dynamic>>> Function()? loadRecentWorkouts;

  @override
  State<PtStudentDetailScreen> createState() => _PtStudentDetailScreenState();
}

class _PtStudentDetailScreenState extends State<PtStudentDetailScreen> {
  late Future<String?> _program;
  late Future<List<Map<String, dynamic>>> _recent;
  bool _openingChat = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    _program = widget.loadActiveProgram?.call() ?? _loadProgram();
    _recent = widget.loadRecentWorkouts?.call() ??
        _workoutLogs(widget.memberId, limit: 6);
  }

  Future<String?> _loadProgram() async {
    final programs = await Supabase.instance.client
        .from('workout_programs')
        .select('name,active,starts_on')
        .eq('member_id', widget.memberId)
        .eq('active', true)
        .order('starts_on', ascending: false);
    for (final program in programs) {
      if (programPeriodStatus(program) == 'Aktif')
        return program['name'] as String?;
    }
    return null;
  }

  Future<void> _createProgram() async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => PtProgramEditorScreen(
          memberId: widget.memberId, memberName: widget.memberName),
    ));
    if (changed == true && mounted) setState(_refresh);
  }

  void _open(Widget screen) {
    Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => screen));
  }

  Future<void> _message() async {
    if (_openingChat) return;
    setState(() => _openingChat = true);
    try {
      final opened = await openPtStudentConversation(
        Navigator.of(context),
        Supabase.instance.client,
        widget.memberId,
        widget.memberName,
      );
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content:
                  Text('Sohbet için aktif üyelik ve PT ataması gerekiyor.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
          isMissingPtChatFunction(error)
              ? 'Canlı mesajlaşma kurulumu eksik. Salon yöneticisine bildir.'
              : 'Sohbet açılamadı. Bağlantını kontrol edip tekrar dene.',
        )));
      }
    } finally {
      if (mounted) setState(() => _openingChat = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.memberName.trim();
    final initials = name
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part.characters.first.toUpperCase())
        .join();

    return Scaffold(
      appBar: AppBar(
        title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Yenile',
            onPressed: () => setState(_refresh),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [AppTheme.panelRaised, AppTheme.panel]),
              border: Border.all(color: AppTheme.line),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Container(
                  width: 64,
                  height: 64,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.panelRaised,
                    border: Border.all(color: AppTheme.lime, width: 2),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(initials,
                        style: const TextStyle(
                          color: AppTheme.lime,
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                        )),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      const Text('● DANIŞAN',
                          style: TextStyle(
                            color: AppTheme.lime,
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                          )),
                      const SizedBox(height: 5),
                      Text(name,
                          style: Theme.of(context).textTheme.headlineSmall),
                    ])),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          _TilePair(
            first: _DetailTile(
              icon: Icons.playlist_add_rounded,
              title: 'Kişiye özel program',
              paired: true,
              subtitle: 'Yeni program oluştur',
              onTap: _createProgram,
            ),
            second: FutureBuilder<String?>(
              future: _program,
              builder: (context, snapshot) => _DetailTile(
                icon: Icons.fitness_center_rounded,
                title: 'Aktif program',
                paired: true,
                subtitle: snapshot.connectionState != ConnectionState.done
                    ? 'Yükleniyor…'
                    : snapshot.hasError
                        ? 'Yüklenemedi'
                        : snapshot.data ?? 'Aktif program yok',
                onTap: snapshot.hasError ? () => setState(_refresh) : null,
              ),
            ),
          ),
          const SizedBox(height: 10),
          _DetailTile(
            icon: Icons.insights_rounded,
            title: 'Gelişim ve ölçüm takibi',
            subtitle: 'Sonuçları ve ölçümleri incele',
            highlighted: true,
            onTap: () => _open(PtMemberProgressScreen(
              memberId: widget.memberId,
              memberName: widget.memberName,
            )),
          ),
          const SizedBox(height: 10),
          _TilePair(
            first: _DetailTile(
              icon: Icons.calendar_view_week_outlined,
              title: 'Haftalık hizmet planı',
              paired: true,
              onTap: () => _open(WeeklyServicePlanScreen(
                memberId: widget.memberId,
                memberName: widget.memberName,
                canEdit: true,
              )),
            ),
            second: _DetailTile(
              icon: Icons.directions_walk_rounded,
              title: 'Paylaşılan aktivite',
              paired: true,
              onTap: () => _open(MemberSharedActivityScreen(
                memberId: widget.memberId,
                memberName: widget.memberName,
              )),
            ),
          ),
          const SizedBox(height: 10),
          _TilePair(
            first: _DetailTile(
              icon: Icons.chat_bubble_outline_rounded,
              title: 'Mesaj gönder',
              paired: true,
              onTap: _openingChat ? null : _message,
            ),
            second: _DetailTile(
              icon: Icons.restaurant_outlined,
              title: 'Beslenme takibi',
              paired: true,
              onTap: () => _open(_StudentNutritionScreen(
                memberId: widget.memberId,
                memberName: widget.memberName,
              )),
            ),
          ),
          const SizedBox(height: 10),
          _DetailTile(
            icon: Icons.monitor_weight_outlined,
            title: 'Yağ ölçümü',
            subtitle: 'Yağ oranını ve vücut kompozisyonunu kaydet',
            onTap: () => _open(PtBodyCompositionScreen(
              memberId: widget.memberId,
              memberName: widget.memberName,
            )),
          ),
          const SizedBox(height: 16),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _recent,
            builder: (context, snapshot) {
              final logs = snapshot.data ?? [];
              return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('Son antrenman kayıtları',
                            style: Theme.of(context).textTheme.titleMedium),
                        if (logs.isNotEmpty)
                          TextButton(
                            onPressed: () => _open(_WorkoutHistoryScreen(
                                memberId: widget.memberId)),
                            child: const Text('Tümünü gör →'),
                          ),
                      ],
                    ),
                    if (snapshot.connectionState != ConnectionState.done)
                      const LinearProgressIndicator()
                    else if (snapshot.hasError)
                      TextButton(
                          onPressed: () => setState(_refresh),
                          child:
                              const Text('Kayıtlar yüklenemedi. Tekrar dene.'))
                    else if (logs.isEmpty)
                      const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text('Henüz antrenman kaydı yok.'))
                    else ...[
                      Text('Son ${logs.length} kayıt',
                          style: const TextStyle(color: AppTheme.muted)),
                      const SizedBox(height: 8),
                      for (final log in logs) _WorkoutCard(log: log),
                    ],
                  ]);
            },
          ),
        ],
      ),
    );
  }
}

class _TilePair extends StatelessWidget {
  const _TilePair({required this.first, required this.second});
  final Widget first, second;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final scaler = MediaQuery.textScalerOf(context);
          final stacked = constraints.maxWidth < 300 || scaler.scale(14) > 18;
          final height = 30 + scaler.scale(14) * 3.6 + scaler.scale(12) * 2.4;
          final leading = SizedBox(height: height, child: first);
          final trailing = SizedBox(height: height, child: second);
          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [leading, const SizedBox(height: 8), trailing],
            );
          }
          return Row(
            children: [
              Expanded(child: leading),
              const SizedBox(width: 10),
              Expanded(child: trailing),
            ],
          );
        },
      );
}

class _DetailTile extends StatelessWidget {
  const _DetailTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.highlighted = false,
    this.paired = false,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool highlighted;
  final bool paired;

  @override
  Widget build(BuildContext context) {
    final foreground = highlighted ? AppTheme.onAccent : AppTheme.ink;
    return Material(
      color: highlighted ? AppTheme.lime : AppTheme.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: highlighted ? AppTheme.lime : AppTheme.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Icon(icon, color: highlighted ? AppTheme.onAccent : AppTheme.lime),
            const SizedBox(width: 9),
            Expanded(
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(title,
                      maxLines: paired ? 3 : null,
                      overflow: paired ? TextOverflow.ellipsis : null,
                      style: TextStyle(
                          color: foreground,
                          fontSize: paired ? 14 : null,
                          height: paired ? 1.2 : null,
                          fontWeight: FontWeight.w800)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(subtitle!,
                        maxLines: paired ? 2 : null,
                        overflow: paired ? TextOverflow.ellipsis : null,
                        style: TextStyle(
                            color: highlighted ? AppTheme.onAccent : AppTheme.muted,
                            fontSize: 12,
                            height: paired ? 1.2 : null)),
                  ],
                ])),
            if (highlighted)
              const Icon(Icons.chevron_right_rounded, color: AppTheme.onAccent),
          ]),
        ),
      ),
    );
  }
}

Future<List<Map<String, dynamic>>> _workoutLogs(String memberId,
        {int offset = 0, required int limit}) async =>
    Supabase.instance.client
        .from('workout_logs')
        .select('id,performed_at,set_number,reps,weight,exercises(name)')
        .eq('member_id', memberId)
        .order('performed_at', ascending: false)
        .order('id', ascending: false)
        .range(offset, offset + limit - 1);

class _WorkoutCard extends StatelessWidget {
  const _WorkoutCard({required this.log});
  final Map<String, dynamic> log;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.fitness_center_rounded,
                color: AppTheme.lime, size: 21),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        (log['exercises'] as Map?)?['name'] as String? ??
                            'Egzersiz',
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, runSpacing: 5, children: [
                      _ChipLabel('${log['reps']} tekrar'),
                      if (log['weight'] != null)
                        _ChipLabel('${log['weight']} kg'),
                      _ChipLabel('Set ${log['set_number']}'),
                      if (log['performed_at'] != null)
                        _ChipLabel(_dateLabel(log['performed_at'])),
                    ]),
                  ]),
            ),
          ]),
        ),
      );
}

class _ChipLabel extends StatelessWidget {
  const _ChipLabel(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
            color: AppTheme.panelRaised,
            borderRadius: BorderRadius.circular(10)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          child: Text(label,
              style: const TextStyle(fontSize: 11, color: AppTheme.muted)),
        ),
      );
}

String _dateLabel(Object? raw) {
  final date = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
  if (date == null) return 'Tarih bilinmiyor';
  String pad(int val) => val.toString().padLeft(2, '0');
  return '${pad(date.day)}.${pad(date.month)} · ${pad(date.hour)}:${pad(date.minute)}';
}

class _WorkoutHistoryScreen extends StatefulWidget {
  const _WorkoutHistoryScreen({required this.memberId});
  final String memberId;

  @override
  State<_WorkoutHistoryScreen> createState() => _WorkoutHistoryScreenState();
}

class _WorkoutHistoryScreenState extends State<_WorkoutHistoryScreen> {
  final _logs = <Map<String, dynamic>>[];
  bool _loading = true;
  bool _more = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    const limit = 30;
    try {
      final rows = await _workoutLogs(widget.memberId,
          offset: _logs.length, limit: limit);
      if (mounted)
        setState(() {
          _logs.addAll(rows);
          _more = rows.length == limit;
          _failed = false;
          _loading = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _failed = true;
          _loading = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Antrenman geçmişi')),
        body: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _logs.length + 1,
          itemBuilder: (context, index) {
            if (index < _logs.length) return _WorkoutCard(log: _logs[index]);
            if (_loading) return const LinearProgressIndicator();
            if (!_more && _logs.isEmpty)
              return const ListTile(title: Text('Henüz antrenman kaydı yok.'));
            if (!_more) return const SizedBox.shrink();
            return TextButton(
              onPressed: () {
                setState(() => _loading = true);
                _load();
              },
              child: Text(
                  _failed ? 'Yüklenemedi. Tekrar dene.' : 'Daha fazla göster'),
            );
          },
        ),
      );
}

class _StudentNutritionScreen extends StatefulWidget {
  const _StudentNutritionScreen(
      {required this.memberId, required this.memberName});
  final String memberId, memberName;

  @override
  State<_StudentNutritionScreen> createState() =>
      _StudentNutritionScreenState();
}

class _StudentNutritionScreenState extends State<_StudentNutritionScreen> {
  late Future<({int water, List<Map<String, dynamic>> meals})?> _records =
      _load();

  Future<({int water, List<Map<String, dynamic>> meals})?> _load() async {
    final client = Supabase.instance.client;
    final consent = await client.rpc<bool>('has_current_health_consent',
        params: {'target_member': widget.memberId});
    if (!consent) return null;
    final now = DateTime.now();
    final dayStart = DateTime(now.year, now.month, now.day).toUtc();
    final dayEnd = DateTime(now.year, now.month, now.day + 1).toUtc();
    final records = await Future.wait([
      client
          .from('water_logs')
          .select('amount_ml')
          .eq('member_id', widget.memberId)
          .gte('logged_at', dayStart.toIso8601String())
          .lt('logged_at', dayEnd.toIso8601String()),
      client
          .from('meals')
          .select('description,meal_type,eaten_at')
          .eq('member_id', widget.memberId)
          .order('eaten_at', ascending: false)
          .limit(30),
    ]);
    return (
      water: records.first.fold<int>(
          0, (total, row) => total + (row['amount_ml'] as num).toInt()),
      meals: records.last
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Beslenme takibi'), actions: [
          IconButton(
              tooltip: 'Yenile',
              onPressed: () => setState(() => _records = _load()),
              icon: const Icon(Icons.refresh_rounded)),
        ]),
        body: FutureBuilder<({int water, List<Map<String, dynamic>> meals})?>(
          future: _records,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done)
              return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError)
              return const Center(
                  child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Beslenme kayıtları yüklenemedi.'),
              ));
            final records = snapshot.data;
            if (records == null)
              return const Center(
                  child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                    'Beslenme kayıtlarını görmek için geçerli atama ve danışanın paylaşım izni gerekiyor.'),
              ));
            const mealLabels = {
              'breakfast': 'Kahvaltı',
              'lunch': 'Öğle',
              'dinner': 'Akşam',
              'snack': 'Ara öğün'
            };
            return ListView(padding: const EdgeInsets.all(16), children: [
              Text(widget.memberName,
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 12),
              _DetailTile(
                  icon: Icons.water_drop_outlined,
                  title: 'Bugünkü su kaydı',
                  subtitle: '${records.water} ml'),
              const SizedBox(height: 16),
              Text('Son öğünler',
                  style: Theme.of(context).textTheme.titleMedium),
              if (records.meals.isEmpty)
                const ListTile(title: Text('Henüz öğün kaydı yok.')),
              for (final meal in records.meals)
                Card(
                    child: ListTile(
                  leading: const Icon(Icons.restaurant_outlined,
                      color: AppTheme.lime),
                  title: Text(mealLabels[meal['meal_type']] ?? 'Öğün'),
                  subtitle: Text(
                      '${meal['description']}\n${_dateLabel(meal['eaten_at'])}'),
                )),
            ]);
          },
        ),
      );
}
