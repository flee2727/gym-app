import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/mix4_ui.dart';
import '../member/program_period.dart';
import '../member/pt_messaging_screen.dart';
import 'pt_program_editor_screen.dart';
import 'pt_student_detail_screen.dart';

typedef PtStudentSummary = ({
  int weeklyDays,
  String? program,
  DateTime? latest
});

class PtStudentsPanel extends StatelessWidget {
  const PtStudentsPanel(
      {super.key,
      required this.students,
      required this.onRefresh,
      this.loadSummary});

  final List<Map<String, dynamic>> students;
  final Future<void> Function() onRefresh;
  final Future<PtStudentSummary> Function(String memberId)? loadSummary;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          children: [
            const Mix4PageHeader(
              eyebrow: 'PT PANELİ',
              title: 'Öğrencilerim',
              subtitle:
                  'Program, gelişim ve antrenman kayıtlarını tek yerden yönet.',
            ),
            const SizedBox(height: 14),
            Align(
                alignment: Alignment.centerLeft,
                child: Mix4Badge(label: '${students.length} AKTİF')),
            const SizedBox(height: 16),
            if (students.isEmpty)
              const Mix4EmptyState(
                icon: Icons.people_outline_rounded,
                title: 'Henüz danışan yok',
                message: 'Salon sahibi sana üye atadığında burada görünür.',
              )
            else ...[
              _FeaturedStudent(
                  key: ValueKey(students.first['id']),
                  student: students.first,
                  loadSummary: loadSummary),
              const SizedBox(height: 22),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('TÜM DANIŞANLAR',
                      style: TextStyle(
                        color: AppTheme.muted,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      )),
                  Text('${students.length} kayıt',
                      style:
                          const TextStyle(color: AppTheme.lime, fontSize: 12)),
                ],
              ),
              const SizedBox(height: 10),
              for (final student in students)
                Card(
                    child: ListTile(
                  leading: _Initials(_name(student), size: 39),
                  title: Text(_name(student),
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: student['phone'] == null
                      ? null
                      : Text(student['phone'].toString()),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _openStudent(context, student),
                )),
            ],
          ],
        ),
      );
}

String _name(Map<String, dynamic> student) {
  final name = (student['full_name'] as String?)?.trim() ?? '';
  return name.isEmpty ? 'Danışan' : name;
}

Future<void> _openStudent(BuildContext context, Map<String, dynamic> student) =>
    Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => PtStudentDetailScreen(
          memberId: student['id'] as String, memberName: _name(student)),
    ));

class _Initials extends StatelessWidget {
  const _Initials(this.name, {required this.size});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: AppTheme.panelRaised,
          border: Border.all(color: AppTheme.lime.withValues(alpha: .3)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
              name
                  .split(RegExp(r'\s+'))
                  .take(2)
                  .map((part) => part.characters.first.toUpperCase())
                  .join(),
              style: TextStyle(
                  color: AppTheme.lime,
                  fontSize: size * .4,
                  fontWeight: FontWeight.w900)),
        ),
      );
}

class _FeaturedStudent extends StatefulWidget {
  const _FeaturedStudent({super.key, required this.student, this.loadSummary});
  final Map<String, dynamic> student;
  final Future<PtStudentSummary> Function(String memberId)? loadSummary;

  @override
  State<_FeaturedStudent> createState() => _FeaturedStudentState();
}

class _FeaturedStudentState extends State<_FeaturedStudent> {
  late Future<PtStudentSummary> _stats = _load();
  bool _openingChat = false;
  String get _id => widget.student['id'] as String;
  String get _memberName => _name(widget.student);

  Future<PtStudentSummary> _load() async {
    final loader = widget.loadSummary;
    if (loader != null) return loader(_id);
    final client = Supabase.instance.client;
    final programs = await client
        .from('workout_programs')
        .select('name,active,starts_on')
        .eq('member_id', _id)
        .eq('active', true)
        .order('starts_on', ascending: false);
    String? program;
    for (final row in programs) {
      if (programPeriodStatus(row) == 'Aktif') {
        program = row['name'] as String?;
        break;
      }
    }
    const zone = Duration(hours: 3);
    final today = DateTime.now().toUtc().add(zone);
    final monday =
        DateTime.utc(today.year, today.month, today.day - (today.weekday - 1));
    final records = await client
        .from('workout_logs')
        .select('performed_at')
        .eq('member_id', _id)
        .gte('performed_at', monday.subtract(zone).toIso8601String())
        .order('performed_at', ascending: false);
    final days = records
        .map((row) => DateTime.tryParse(row['performed_at'] as String? ?? ''))
        .whereType<DateTime>()
        .map((date) => date.toUtc().add(zone))
        .toList();
    return (
      weeklyDays: days.map((day) => day.day).toSet().length,
      program: program,
      latest: days.firstOrNull
    );
  }

  Future<void> _message() async {
    if (_openingChat) return;
    setState(() => _openingChat = true);
    try {
      final opened = await openPtStudentConversation(
        Navigator.of(context),
        Supabase.instance.client,
        _id,
        _memberName,
      );
      if (!opened && mounted)
        _notice('Sohbet için aktif üyelik ve PT ataması gerekiyor.');
    } catch (error) {
      if (mounted)
        _notice(isMissingPtChatFunction(error)
            ? 'Canlı mesajlaşma kurulumu eksik.'
            : 'Sohbet açılamadı. Tekrar dene.');
    } finally {
      if (mounted) setState(() => _openingChat = false);
    }
  }

  void _notice(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _call(String phone) async {
    try {
      if (await launchUrl(Uri(scheme: 'tel', path: phone),
          mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Some devices do not have a telephone app.
    }
    if (mounted) _notice('Arama ekranı açılamadı.');
  }

  Future<void> _createProgram() async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) =>
          PtProgramEditorScreen(memberId: _id, memberName: _memberName),
    ));
    if (changed == true && mounted) setState(() => _stats = _load());
  }

  @override
  Widget build(BuildContext context) {
    final phone = (widget.student['phone'] as String?)?.trim() ?? '';
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [AppTheme.panelRaised, AppTheme.panel]),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.lime.withValues(alpha: .32)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _openStudent(context, widget.student),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              _Initials(_memberName, size: 56),
              const SizedBox(width: 11),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    const Text('AKTİF DANIŞAN',
                        style: TextStyle(
                          color: AppTheme.lime,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        )),
                    const SizedBox(height: 4),
                    Text(_memberName,
                        style: Theme.of(context).textTheme.titleLarge),
                    if (phone.isNotEmpty)
                      Text(phone,
                          style: const TextStyle(color: AppTheme.muted)),
                  ])),
              const Icon(Icons.chevron_right_rounded, color: AppTheme.lime),
            ]),
          ),
        ),
        const Divider(height: 23),
        FutureBuilder<PtStudentSummary>(
          future: _stats,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done)
              return const LinearProgressIndicator();
            if (snapshot.hasError) {
              return TextButton(
                  onPressed: () => setState(() => _stats = _load()),
                  child: const Text('Özet yüklenemedi. Tekrar dene.'));
            }
            final data = snapshot.data!;
            return Wrap(spacing: 8, runSpacing: 8, children: [
              _Summary(
                  label: 'Bu hafta',
                  value: '${data.weeklyDays} antrenman günü'),
              if (data.latest case final DateTime date)
                _Summary(
                    label: 'Son kayıt',
                    value: MaterialLocalizations.of(context)
                        .formatCompactDate(date)),
              _Summary(label: 'Aktif program', value: data.program ?? 'Yok'),
            ]);
          },
        ),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 6, children: [
          if (phone.isNotEmpty)
            OutlinedButton.icon(
                onPressed: () => _call(phone),
                icon: const Icon(Icons.call_outlined),
                label: const Text('Ara')),
          OutlinedButton.icon(
              onPressed: _openingChat ? null : _message,
              icon: const Icon(Icons.chat_bubble_outline_rounded),
              label: const Text('Mesaj')),
          FilledButton.icon(
              onPressed: _createProgram,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: const Text('Program')),
        ]),
      ]),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.label, required this.value});
  final String label, value;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: AppTheme.panelRaised,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.line),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label,
                style: const TextStyle(color: AppTheme.muted, fontSize: 11)),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
          ]),
        ),
      );
}
