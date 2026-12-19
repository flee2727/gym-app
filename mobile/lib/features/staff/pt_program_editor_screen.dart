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
    _loadCatalogue();
  }

  void _loadCatalogue() {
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
        if (snapshot.hasError) return Center(child: FilledButton(onPressed: () => setState(_loadCatalogue), child: const Text('Kataloğu yeniden yükle')));
        final exercises = snapshot.data ?? [];
        return ListView(padding: const EdgeInsets.all(16), children: [
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Aylık antrenman programı', style: Theme.of(context).textTheme.titleMedium),
            const Text('Plan bugünden itibaren bir takvim ayı geçerlidir. Seçilen haftalık günler bu dönem boyunca gösterilir.'),
            const SizedBox(height: 8),
            TextField(controller: _name, decoration: const InputDecoration(labelText: 'Program adı', border: OutlineInputBorder())),
            const SizedBox(height: 8),
            TextField(controller: _notes, maxLines: 2, decoration: const InputDecoration(labelText: 'Genel koç notu (isteğe bağlı)', border: OutlineInputBorder())),
          ]))),
          const SizedBox(height: 12),
          Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Aylık programın günleri', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              const Text('Programı dolduracağın günleri seç. Boş günler programa eklenmez.'),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final weekday in weekDayLabels) FilterChip(
                  label: Text(weekday),
                  selected: _days.any((day) => day.title.text == weekday),
                  onSelected: _saving ? null : (selected) {
                    if (selected) { _addDay(weekday); }
                    else if (_days.length > 1) { _removeDay(_days.indexWhere((day) => day.title.text == weekday)); }
                  },
                ),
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
  late String? selected = widget.exercises.length == 1 ? widget.exercises.first['id'] as String : null;
  final search = TextEditingController();
  String group = 'Tümü';
  String? validation;
  final sets = TextEditingController();
  final reps = TextEditingController();
  final weight = TextEditingController();
  final rest = TextEditingController();
  final notes = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    sets.dispose();
    reps.dispose();
    weight.dispose();
    rest.dispose();
    notes.dispose();
    super.dispose();
  }

  void _finish() {
    final setCount = int.tryParse(sets.text);
    final restCount = int.tryParse(rest.text);
    final kg = double.tryParse(weight.text.replaceAll(',', '.'));
    if (selected == null || setCount == null || setCount < 1 || setCount > 20 || reps.text.trim().isEmpty || reps.text.length > 40 || (rest.text.isNotEmpty && (restCount == null || restCount < 0 || restCount > 3600)) || (weight.text.isNotEmpty && (kg == null || !kg.isFinite || kg < 0))) {
      setState(() => validation = 'Hareket seç ve geçerli kayıt bilgilerini gir.');
      return;
    }
    final item = <String, dynamic>{
      'exercise_id': selected,
      'exercise_name': widget.exercises.firstWhere((e) => e['id'] == selected)['name'],
      'target_sets': int.parse(sets.text),
      'target_reps': reps.text.trim(),
      'target_weight': double.tryParse(weight.text.replaceAll(',', '.')),
      'rest_seconds': restCount ?? 0,
      'notes': notes.text.trim(),
    };
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.pop(context, item);
  }

  static const categories = ['Tümü','Göğüs','Sırt','Omuz','Ön kol','Arka kol','Bacak','Kalça','Kardiyo','Karın'];
  bool inGroup(Map<String, dynamic> item) {
    final raw = (item['muscle_group'] ?? '').toString().toLowerCase();
    if (group == 'Tümü') return true;
    if (group == 'Bacak') return raw.contains('bacak') || raw.contains('baldır');
    if (group == 'Karın') return raw.contains('karın') || raw.contains('gövde');
    return raw.contains(group.toLowerCase());
  }
  @override
  Widget build(BuildContext context) {
    final term = search.text.trim().toLowerCase();
    final visible = widget.exercises.where((e) => inGroup(e) && '${e['name']} ${e['muscle_group']}'.toLowerCase().contains(term)).toList();
    return AlertDialog(
      title: const Text('Egzersiz seç'),
      content: SizedBox(width: 480, child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: search, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Hareket ara', prefixIcon: Icon(Icons.search))),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 4, children: categories.map((c) => ChoiceChip(label: Text(c), selected: group == c, onSelected: (_) => setState(() => group = c))).toList()),
        const SizedBox(height: 8),
        SizedBox(height: 165, child: visible.isEmpty ? const Center(child: Text('Hareket bulunamadı')) : ListView.builder(
          itemCount: visible.length,
          itemBuilder: (context, i) {
            final e = visible[i];
            return ListTile(
              dense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 6),
              leading: Icon(selected == e['id'] ? Icons.check_circle : Icons.radio_button_unchecked),
              title: Text(e['name'].toString()), subtitle: Text(e['muscle_group'].toString()),
              selected: selected == e['id'], onTap: () => setState(() { selected = e['id'] as String; validation = null; }),
            );
          },
        )),
        if (selected != null) Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text('Seçili: ${widget.exercises.firstWhere((e) => e['id'] == selected)['name']}', style: const TextStyle(fontWeight: FontWeight.w700))),
        const Divider(),
        TextField(controller: sets, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Set sayısı')),
        const SizedBox(height: 8),
        TextField(controller: reps, decoration: const InputDecoration(labelText: 'Tekrar')),
        const SizedBox(height: 8),
        TextField(controller: weight, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Ağırlık (kg, isteğe bağlı)')),
        const SizedBox(height: 8),
        TextField(controller: rest, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Dinlenme (saniye, isteğe bağlı)')),
        const SizedBox(height: 8),
        TextField(controller: notes, maxLines: 2, decoration: const InputDecoration(labelText: 'Teknik notu')),
        if (validation != null) Text(validation!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ]))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
        FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(0, 48)), onPressed: _finish, child: const Text('Güne ekle')),
      ],
    );
  }

}

class _TrainingDayDraft {
  _TrainingDayDraft(String value) : title = TextEditingController(text: value);
  final TextEditingController title;
  final List<Map<String, dynamic>> items = [];
  void dispose() => title.dispose();
}
