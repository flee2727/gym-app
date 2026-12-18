import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'weekly_service_plan_screen.dart' show weekDayLabels;

class PtProgramEditorScreen extends StatefulWidget {
  const PtProgramEditorScreen({
    super.key, required this.memberId, required this.memberName,
    this.exercisesLoader, this.saveProgram,
  });
  final String memberId;
  final String memberName;
  final Future<List<Map<String, dynamic>>> Function()? exercisesLoader;
  final Future<void> Function(Map<String, dynamic>)? saveProgram;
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
  final _retiredDays = <_TrainingDayDraft>{};

  @override
  void initState() {
    super.initState();
    _exercises = Future<List<Map<String, dynamic>>>.sync(
      widget.exercisesLoader ?? () async => List<Map<String, dynamic>>.from(
        await _client.from('exercises').select('id,name,muscle_group').order('name'),
      ),
    ).timeout(const Duration(seconds: 15));
  }

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    for (final day in [..._days, ..._retiredDays]) { day.dispose(); }
    _retiredDays.clear();
    super.dispose();
  }

  void _addDay(String weekday) {
    if (_saving || _days.any((day) => day.title.text == weekday)) return;
    setState(() {
      _days.add(_TrainingDayDraft(weekday));
      _days.sort((a, b) => weekDayLabels.indexOf(a.title.text).compareTo(weekDayLabels.indexOf(b.title.text)));
    });
  }

  void _addNextDay() {
    for (final weekday in weekDayLabels) {
      if (!_days.any((day) => day.title.text == weekday)) {
        _addDay(weekday);
        return;
      }
    }
  }

  void _removeDay(int index) {
    final day = _days[index];
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _days.removeAt(index);
      _retiredDays.add(day);
    });
    // The TextField must be detached before its controller is disposed.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_retiredDays.remove(day)) day.dispose();
    });
  }

  Future<void> _addExercise(_TrainingDayDraft day, List<Map<String, dynamic>> exercises) async {
    if (exercises.isEmpty || _saving) return;
    final item = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _ExerciseEditorDialog(exercises: exercises),
    );
    if (!mounted || item == null || !_days.contains(day)) return;
    setState(() { day.items.add(item); });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_name.text.trim().isEmpty || _days.isEmpty || _days.any((d) => d.title.text.trim().isEmpty || d.items.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Program adı, her günün adı ve en az bir egzersiz gerekli.')));
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final route = ModalRoute.of(context);
    setState(() => _saving = true);
    var saved = false;
    try {
      final payload = _days.asMap().entries.map((entry) {
        final day = entry.value;
        return {
          'title': day.title.text.trim(),
          'items': day.items.map((item) => {
            'exercise_id': item['exercise_id'],
            'target_sets': item['target_sets'],
            'target_reps': item['target_reps'],
            'target_weight': item['target_weight'],
            'rest_seconds': item['rest_seconds'],
            'notes': item['notes'],
            'program_note': _notes.text.trim(),
          }).toList(),
        };
      }).toList();

      final params = <String, dynamic>{
        'target_member': widget.memberId,
        'program_name': _name.text.trim(),
        'program_start': DateTime.now().toIso8601String().substring(0, 10),
        'program_days': payload,
      };
      final save = widget.saveProgram;
      if (save != null) {
        await save(params);
      } else {
        await _client.rpc('create_individual_workout_program', params: params);
      }
      if (mounted && route?.isCurrent == true) {
        saved = true;
        Navigator.pop(context, true);
      }
    } catch (_) {
      if (mounted && route?.isCurrent == true) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Program kaydedilemedi. Hesap yetkisini ve danışan atamasını kontrol et.')));
    } finally {
      if (mounted && !saved && route?.isCurrent == true) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('${widget.memberName} • Kişisel program')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _exercises,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return const Center(child: Text('Egzersiz kataloğu yüklenemedi.'));
        final exercises = snapshot.data ?? [];
        return ListView(padding: const EdgeInsets.all(16), children: [
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Program sadece bu danışana atanır', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            TextField(controller: _name, decoration: const InputDecoration(labelText: 'Program adı', border: OutlineInputBorder())),
            const SizedBox(height: 8),
            TextField(controller: _notes, maxLines: 2, decoration: const InputDecoration(labelText: 'Genel koç notu (isteğe bağlı)', border: OutlineInputBorder())),
          ]))),
          const SizedBox(height: 12),
          Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Haftalık plan', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              const Text('Programı dolduracağın günleri seç. Boş günler programa eklenmez.'),
              const SizedBox(height: 8),
              for (final weekday in weekDayLabels) Row(children: [
                Expanded(child: Text(weekday)),
                if (_days.any((day) => day.title.text == weekday))
                  const Padding(padding: EdgeInsets.all(10), child: Text('Seçili'))
                else TextButton(onPressed: _saving ? null : () => _addDay(weekday), child: const Text('Ekle')),
              ]),
            ],
          ))),
          const SizedBox(height: 12),
          ..._days.asMap().entries.map((entry) {
            final index = entry.key;
            final day = entry.value;
            return Card(key: ObjectKey(day), child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: TextField(controller: day.title, readOnly: true, decoration: InputDecoration(labelText: 'Gün ${index + 1} adı'))),
                if (_days.length > 1) IconButton(onPressed: _saving ? null : () => _removeDay(index), icon: const Icon(Icons.delete_outline)),
              ]),
              ...day.items.asMap().entries.map((item) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.fitness_center),
                title: Text(item.value['exercise_name'] as String),
                subtitle: Text('${item.value['target_sets']} set • ${item.value['target_reps']} tekrar • Dinlenme ${item.value['rest_seconds']} sn'),
                trailing: IconButton(onPressed: _saving ? null : () => setState(() { day.items.removeAt(item.key); }), icon: const Icon(Icons.close)),
              )),
              OutlinedButton.icon(onPressed: exercises.isEmpty || _saving ? null : () => _addExercise(day, exercises), icon: const Icon(Icons.add), label: const Text('Bu güne egzersiz ekle')),
            ])));
          }),
          OutlinedButton.icon(
            onPressed: _saving || _days.length >= 7 ? null : _addNextDay,
            icon: const Icon(Icons.calendar_view_week), label: const Text('Yeni antrenman günü ekle (en fazla 7)'),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: _saving ? null : _save, icon: const Icon(Icons.send), label: Text(_saving ? 'Danışana atanıyor...' : 'Programı danışana gönder')),
        ]);
      },
    ),
  );
}

class _ExerciseEditorDialog extends StatefulWidget {
  const _ExerciseEditorDialog({required this.exercises});
  final List<Map<String, dynamic>> exercises;
  @override
  State<_ExerciseEditorDialog> createState() => _ExerciseEditorDialogState();
}

class _ExerciseEditorDialogState extends State<_ExerciseEditorDialog> {
  late String? selected = widget.exercises.first['id'] as String;
  final sets = TextEditingController(text: '3');
  final reps = TextEditingController(text: '10-12');
  final weight = TextEditingController();
  final rest = TextEditingController(text: '90');
  final notes = TextEditingController();

  @override
  void dispose() {
    sets.dispose();
    reps.dispose();
    weight.dispose();
    rest.dispose();
    notes.dispose();
    super.dispose();
  }

  void _finish() {
    if (selected == null || (int.tryParse(sets.text) ?? 0) <= 0 || reps.text.trim().isEmpty) return;
    final item = <String, dynamic>{
      'exercise_id': selected,
      'exercise_name': widget.exercises.firstWhere((e) => e['id'] == selected)['name'],
      'target_sets': int.parse(sets.text),
      'target_reps': reps.text.trim(),
      'target_weight': double.tryParse(weight.text.replaceAll(',', '.')),
      'rest_seconds': int.tryParse(rest.text) ?? 90,
      'notes': notes.text.trim(),
    };
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.pop(context, item);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
      title: const Text('Egzersiz ekle'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(
          value: selected, isExpanded: true,
          decoration: const InputDecoration(labelText: 'Egzersiz'),
          items: widget.exercises.map((e) => DropdownMenuItem(value: e['id'] as String, child: Text('${e['name']} • ${e['muscle_group']}'))).toList(),
          onChanged: (v) => setState(() { selected = v; }),
        ),
        TextField(controller: sets, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Set sayısı')),
        TextField(controller: reps, decoration: const InputDecoration(labelText: 'Tekrar (örn. 10-12)')),
        TextField(controller: weight, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Hedef ağırlık (kg, isteğe bağlı)')),
        TextField(controller: rest, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Dinlenme (saniye)')),
        TextField(controller: notes, maxLines: 2, decoration: const InputDecoration(labelText: 'Teknik notu')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
        FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(0, 48)), onPressed: _finish, child: const Text('Güne ekle')),
      ],
  );
}

class _TrainingDayDraft {
  _TrainingDayDraft(String value) : title = TextEditingController(text: value);
  final TextEditingController title;
  final List<Map<String, dynamic>> items = [];
  void dispose() => title.dispose();
}
