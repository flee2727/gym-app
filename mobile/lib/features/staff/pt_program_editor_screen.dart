import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/mix4_ui.dart';
import '../../core/widgets/settled_dialog.dart';

class PtProgramEditorScreen extends StatefulWidget {
  const PtProgramEditorScreen(
      {super.key,
      required this.memberId,
      required this.memberName,
      this.loadExercises});
  final String memberId;
  final String memberName;
  final Future<List<Map<String, dynamic>>> Function()? loadExercises;
  @override
  State<PtProgramEditorScreen> createState() => _PtProgramEditorScreenState();
}

class _PtProgramEditorScreenState extends State<PtProgramEditorScreen> {
  SupabaseClient get _client => Supabase.instance.client;
  final _name = TextEditingController();
  final _notes = TextEditingController();
  late Future<List<Map<String, dynamic>>> _exercises;
  final List<_TrainingDayDraft> _days = [_TrainingDayDraft('Pazartesi')];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _exercises = _loadExercises();
  }

  Future<List<Map<String, dynamic>>> _loadExercises() =>
      widget.loadExercises?.call() ??
      _client
          .from('exercises')
          .select('id,name,muscle_group')
          .order('name')
          .then((rows) => List<Map<String, dynamic>>.from(rows));

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _addExercise(
      _TrainingDayDraft day, List<Map<String, dynamic>> exercises) async {
    if (exercises.isEmpty) return;
    String? selected;
    String search = '';
    final sets = TextEditingController(text: '3');
    final reps = TextEditingController(text: '10-12');
    final weight = TextEditingController();
    final rest = TextEditingController(text: '90');
    final notes = TextEditingController();
    final ok = await showSettledDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, refresh) => AlertDialog(
                  title: const Text('Egzersiz ekle'),
                  content: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                    TextField(
                      decoration: const InputDecoration(
                          labelText: 'Hareket veya kas grubu ara',
                          prefixIcon: Icon(Icons.search)),
                      onChanged: (value) =>
                          refresh(() => search = value.trim().toLowerCase()),
                    ),
                    DropdownButtonFormField<String>(
                      value: selected,
                      isExpanded: true,
                      hint: const Text('Katalogdan hareket seç'),
                      decoration: const InputDecoration(labelText: 'Egzersiz'),
                      items: exercises
                          .where((e) =>
                              e['id'] == selected ||
                              '${e['name']} ${e['muscle_group']}'
                                  .toLowerCase()
                                  .contains(search))
                          .map((e) => DropdownMenuItem(
                              value: e['id'] as String,
                              child: Text('${e['name']} • ${e['muscle_group']}',
                                  overflow: TextOverflow.ellipsis)))
                          .toList(),
                      onChanged: (v) => refresh(() => selected = v),
                    ),
                    TextField(
                        controller: sets,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Set sayısı')),
                    TextField(
                        controller: reps,
                        decoration: const InputDecoration(
                            labelText: 'Tekrar (örn. 10-12)')),
                    TextField(
                        controller: weight,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                            labelText: 'Hedef ağırlık (kg, isteğe bağlı)')),
                    TextField(
                        controller: rest,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: 'Dinlenme (saniye)')),
                    TextField(
                        controller: notes,
                        maxLines: 2,
                        decoration:
                            const InputDecoration(labelText: 'Teknik notu')),
                  ])),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Vazgeç')),
                    FilledButton(
                        onPressed: selected == null
                            ? null
                            : () => Navigator.pop(ctx, true),
                        child: const Text('Güne ekle')),
                  ],
                )));
    if (mounted &&
        ok == true &&
        selected != null &&
        (int.tryParse(sets.text) ?? 0) > 0 &&
        reps.text.trim().isNotEmpty) {
      setState(() => day.items.add({
            'exercise_id': selected,
            'exercise_name':
                exercises.firstWhere((e) => e['id'] == selected)['name'],
            'target_sets': int.parse(sets.text),
            'target_reps': reps.text.trim(),
            'target_weight': double.tryParse(weight.text.replaceAll(',', '.')),
            'rest_seconds': int.tryParse(rest.text) ?? 90,
            'notes': notes.text.trim(),
          }));
    }
    sets.dispose();
    reps.dispose();
    weight.dispose();
    rest.dispose();
    notes.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty ||
        _days.isEmpty ||
        _days.any((d) => d.title.trim().isEmpty || d.items.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Program adı, her günün adı ve en az bir egzersiz gerekli.')));
      return;
    }
    setState(() => _saving = true);
    try {
      final payload = _days.asMap().entries.map((entry) {
        final day = entry.value;
        return {
          'title': day.title.trim(),
          'items': day.items
              .map((item) => {
                    'exercise_id': item['exercise_id'],
                    'target_sets': item['target_sets'],
                    'target_reps': item['target_reps'],
                    'target_weight': item['target_weight'],
                    'rest_seconds': item['rest_seconds'],
                    'notes': item['notes'],
                    'program_note': _notes.text.trim(),
                  })
              .toList(),
        };
      }).toList();

      await _client.rpc('create_individual_workout_program', params: {
        'target_member': widget.memberId,
        'program_name': _name.text.trim(),
        'program_start': DateTime.now().toIso8601String().substring(0, 10),
        'program_days': payload,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                'Program yalnızca ${widget.memberName} için oluşturuldu ve hesabına atandı.')));
        Navigator.pop(context, true);
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Program kaydedilemedi. PT danışan atamasını ve migration durumunu kontrol et.')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  static const _weekdays = [
    'Pazartesi',
    'Salı',
    'Çarşamba',
    'Perşembe',
    'Cuma',
    'Cumartesi',
    'Pazar',
  ];

  void _addDay() {
    final usedTitles = _days.map((day) => day.title.trim()).toSet();
    final title = _weekdays.firstWhere((day) => !usedTitles.contains(day));
    setState(() => _days.add(_TrainingDayDraft(title)));
  }

  Future<void> _editDay(_TrainingDayDraft day) async {
    final title = TextEditingController(text: day.title);
    final result = await showSettledDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Antrenman günü adı'),
        content: TextField(
          controller: title,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Gün adı'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, title.text.trim()),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    title.dispose();
    if (mounted && result != null && result.isNotEmpty) {
      setState(() => day.title = result);
    }
  }

  InputDecoration _fieldDecoration(String label, IconData icon,
          {bool multiline = false}) =>
      InputDecoration(
        labelText: label,
        alignLabelWithHint: multiline,
        suffixIcon: Icon(icon, color: AppTheme.muted),
        filled: true,
        fillColor: AppTheme.panel,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppTheme.line),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          toolbarHeight: 20 + MediaQuery.textScalerOf(context).scale(30),
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(height: 1, color: AppTheme.line),
          ),
          title: Row(
            children: [
              Container(
                height: 40,
                width: 40,
                decoration: BoxDecoration(
                  color: AppTheme.lime,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.fitness_center_rounded,
                    color: AppTheme.onAccent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Kişisel program',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    Text(widget.memberName.toUpperCase(),
                        style: const TextStyle(
                            color: AppTheme.muted,
                            fontSize: 11,
                            letterSpacing: 0.7,
                            fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ],
          ),
        ),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _exercises,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Mix4EmptyState(
                        icon: Icons.cloud_off_rounded,
                        title: 'Egzersiz kataloğu yüklenemedi',
                        message: 'Bağlantını kontrol edip yeniden dene.',
                      ),
                      TextButton(
                        onPressed: () =>
                            setState(() => _exercises = _loadExercises()),
                        child: const Text('Tekrar dene'),
                      ),
                    ],
                  ),
                ),
              );
            }
            final exercises = snapshot.data ?? [];
            return SafeArea(
              top: false,
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
                children: [
                  Row(
                    children: [
                      const Icon(Icons.circle, color: AppTheme.lime, size: 8),
                      const SizedBox(width: 7),
                      const Expanded(
                        child: Text('PT PROGRAM',
                            style: TextStyle(
                                color: AppTheme.lime,
                                fontWeight: FontWeight.w800)),
                      ),
                      Mix4Badge(label: '${_days.length} GÜN'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('Yeni program',
                      style: TextStyle(
                          fontFamily: AppTheme.displayFont,
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                          height: 1.12)),
                  const SizedBox(height: 8),
                  const Text(
                    'Program yalnızca bu danışana atanır. Günleri ve egzersizleri birlikte planla.',
                    style: TextStyle(
                        color: AppTheme.muted, fontSize: 15, height: 1.45),
                  ),
                  const SizedBox(height: 30),
                  const Row(children: [
                    Icon(Icons.monitor_heart_outlined,
                        color: AppTheme.muted, size: 19),
                    SizedBox(width: 9),
                    Expanded(child: Mix4SectionTitle(title: 'Program Bilgisi')),
                  ]),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _name,
                    enabled: !_saving,
                    textCapitalization: TextCapitalization.sentences,
                    decoration:
                        _fieldDecoration('Program adı', Icons.edit_outlined),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _notes,
                    enabled: !_saving,
                    minLines: 3,
                    maxLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: _fieldDecoration(
                        'Genel koç notu (isteğe bağlı)', Icons.notes_rounded,
                        multiline: true),
                  ),
                  const SizedBox(height: 30),
                  for (final (index, day) in _days.indexed) ...[
                    Mix4SectionTitle(title: 'Gün ${index + 1}: ${day.title}'),
                    const SizedBox(height: 12),
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Expanded(
                                  child: Align(
                                alignment: Alignment.centerLeft,
                                child: Mix4Badge(label: 'GÜN ${index + 1}'),
                              )),
                              IconButton(
                                tooltip: 'Gün adını düzenle',
                                onPressed: _saving ? null : () => _editDay(day),
                                icon: const Icon(Icons.edit_outlined, size: 20),
                              ),
                              if (_days.length > 1)
                                IconButton(
                                  tooltip: 'Günü kaldır',
                                  onPressed: _saving
                                      ? null
                                      : () => setState(() {
                                            _days.remove(day);
                                          }),
                                  icon: const Icon(Icons.delete_outline,
                                      size: 20),
                                )
                              else
                                const Icon(Icons.calendar_today_outlined,
                                    color: AppTheme.muted, size: 18),
                            ]),
                            Text(day.title,
                                style: const TextStyle(
                                    fontFamily: AppTheme.displayFont,
                                    fontSize: 21,
                                    fontWeight: FontWeight.w700)),
                            for (final (itemIndex, item) in day.items.indexed)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(item['exercise_name'] as String),
                                subtitle: Text(
                                    '${item['target_sets']} set • ${item['target_reps']} tekrar • ${item['rest_seconds']} sn dinlenme'),
                                trailing: IconButton(
                                  tooltip: 'Egzersizi kaldır',
                                  onPressed: _saving
                                      ? null
                                      : () => setState(
                                          () => day.items.removeAt(itemIndex)),
                                  icon: const Icon(Icons.close),
                                ),
                              ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: _saving || exercises.isEmpty
                                  ? null
                                  : () => _addExercise(day, exercises),
                              icon: const Icon(Icons.add, color: AppTheme.lime),
                              label: const Text('Bu güne egzersiz ekle'),
                            ),
                            if (exercises.isEmpty)
                              const Text('Katalogda egzersiz bulunamadı.',
                                  style: TextStyle(color: AppTheme.muted)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  Card(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      leading: const Icon(Icons.calendar_month_outlined,
                          color: AppTheme.muted),
                      title: const Text('Yeni antrenman günü ekle',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('En fazla 7 gün'),
                      enabled: !_saving && _days.length < 7,
                      onTap: _saving || _days.length >= 7 ? null : _addDay,
                    ),
                  ),
                  const SizedBox(height: 24),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                            color: AppTheme.lime.withValues(alpha: 0.22),
                            blurRadius: 17,
                            offset: const Offset(0, 5)),
                      ],
                    ),
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.lime,
                        foregroundColor: AppTheme.onAccent,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 15),
                        minimumSize: const Size.fromHeight(54),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: _saving ? null : _save,
                      icon: const Icon(Icons.send_outlined),
                      label: Text(
                        _saving
                            ? 'Danışana atanıyor…'
                            : 'Programı danışana gönder',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
}

class _TrainingDayDraft {
  _TrainingDayDraft(this.title);
  String title;
  final List<Map<String, dynamic>> items = [];
}
