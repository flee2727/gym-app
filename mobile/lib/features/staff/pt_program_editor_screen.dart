import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PtProgramEditorScreen extends StatefulWidget {
  const PtProgramEditorScreen({super.key, required this.memberId, required this.memberName});
  final String memberId;
  final String memberName;
  @override
  State<PtProgramEditorScreen> createState() => _PtProgramEditorScreenState();
}

class _PtProgramEditorScreenState extends State<PtProgramEditorScreen> {
  final _client = Supabase.instance.client;
  final _name = TextEditingController();
  final _notes = TextEditingController();
  late Future<List<Map<String, dynamic>>> _exercises;
  final List<_TrainingDayDraft> _days = [_TrainingDayDraft('Pazartesi')];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _exercises = _client.from('exercises').select('id,name,muscle_group').order('name')
      .then((rows) => List<Map<String, dynamic>>.from(rows));
  }

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    for (final day in _days) { day.dispose(); }
    super.dispose();
  }

  Future<void> _addExercise(_TrainingDayDraft day, List<Map<String, dynamic>> exercises) async {
    if (exercises.isEmpty) return;
    String? selected = exercises.first['id'] as String;
    final sets = TextEditingController(text: '3');
    final reps = TextEditingController(text: '10-12');
    final weight = TextEditingController();
    final rest = TextEditingController(text: '90');
    final notes = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
      title: const Text('Egzersiz ekle'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(
          value: selected, isExpanded: true,
          decoration: const InputDecoration(labelText: 'Egzersiz'),
          items: exercises.map((e) => DropdownMenuItem(value: e['id'] as String, child: Text('${e['name']} • ${e['muscle_group']}'))).toList(),
          onChanged: (v) => refresh(() => selected = v),
        ),
        TextField(controller: sets, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Set sayısı')),
        TextField(controller: reps, decoration: const InputDecoration(labelText: 'Tekrar (örn. 10-12)')),
        TextField(controller: weight, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Hedef ağırlık (kg, isteğe bağlı)')),
        TextField(controller: rest, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Dinlenme (saniye)')),
        TextField(controller: notes, maxLines: 2, decoration: const InputDecoration(labelText: 'Teknik notu')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Güne ekle')),
      ],
    )));
    if (ok == true && selected != null && (int.tryParse(sets.text) ?? 0) > 0 && reps.text.trim().isNotEmpty) {
      setState(() => day.items.add({
        'exercise_id': selected,
        'exercise_name': exercises.firstWhere((e) => e['id'] == selected)['name'],
        'target_sets': int.parse(sets.text),
        'target_reps': reps.text.trim(),
        'target_weight': double.tryParse(weight.text.replaceAll(',', '.')),
        'rest_seconds': int.tryParse(rest.text) ?? 90,
        'notes': notes.text.trim(),
      }));
    }
    sets.dispose(); reps.dispose(); weight.dispose(); rest.dispose(); notes.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _days.isEmpty || _days.any((d) => d.title.text.trim().isEmpty || d.items.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Program adı, her günün adı ve en az bir egzersiz gerekli.')));
      return;
    }
    setState(() => _saving = true);
    try {
      final ptId = _client.auth.currentUser!.id;
      final program = await _client.from('workout_programs').insert({
        'pt_id': ptId,
        'member_id': widget.memberId,
        'name': _name.text.trim(),
        'active': true,
        'starts_on': DateTime.now().toIso8601String().substring(0, 10),
      }).select('id').single();
      for (var i = 0; i < _days.length; i++) {
        final day = _days[i];
        final createdDay = await _client.from('workout_days').insert({
          'program_id': program['id'],
          'day_number': i + 1,
          'title': day.title.text.trim(),
        }).select('id').single();
        for (var j = 0; j < day.items.length; j++) {
          final item = day.items[j];
          await _client.from('workout_items').insert({
            'day_id': createdDay['id'],
            'exercise_id': item['exercise_id'],
            'target_sets': item['target_sets'],
            'target_reps': item['target_reps'],
            'target_weight': item['target_weight'],
            'notes': [
              if ((item['rest_seconds'] as int) > 0) 'Dinlenme: ${item['rest_seconds']} sn',
              if ((item['notes'] as String).isNotEmpty) item['notes'],
              if (_notes.text.trim().isNotEmpty) _notes.text.trim(),
            ].join(' • '),
            'sort_order': j,
          });
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Program yalnızca ${widget.memberName} için oluşturuldu ve hesabına atandı.')));
        Navigator.pop(context, true);
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Program kaydedilemedi. PT danışan atamasını ve migration durumunu kontrol et.')));
    } finally {
      if (mounted) setState(() => _saving = false);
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
          ..._days.asMap().entries.map((entry) {
            final index = entry.key;
            final day = entry.value;
            return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: TextField(controller: day.title, decoration: InputDecoration(labelText: 'Gün ${index + 1} adı'))),
                if (_days.length > 1) IconButton(onPressed: () => setState(() { _days.removeAt(index).dispose(); }), icon: const Icon(Icons.delete_outline)),
              ]),
              ...day.items.asMap().entries.map((item) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.fitness_center),
                title: Text(item.value['exercise_name'] as String),
                subtitle: Text('${item.value['target_sets']} set • ${item.value['target_reps']} tekrar • Dinlenme ${item.value['rest_seconds']} sn'),
                trailing: IconButton(onPressed: () => setState(() => day.items.removeAt(item.key)), icon: const Icon(Icons.close)),
              )),
              OutlinedButton.icon(onPressed: exercises.isEmpty ? null : () => _addExercise(day, exercises), icon: const Icon(Icons.add), label: const Text('Bu güne egzersiz ekle')),
            ])));
          }),
          OutlinedButton.icon(
            onPressed: _days.length >= 7 ? null : () => setState(() => _days.add(_TrainingDayDraft('Gün ${_days.length + 1}'))),
            icon: const Icon(Icons.calendar_view_week), label: const Text('Yeni antrenman günü ekle (en fazla 7)'),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: _saving ? null : _save, icon: const Icon(Icons.send), label: Text(_saving ? 'Danışana atanıyor...' : 'Programı danışana gönder')),
        ]);
      },
    ),
  );
}

class _TrainingDayDraft {
  _TrainingDayDraft(String value) : title = TextEditingController(text: value);
  final TextEditingController title;
  final List<Map<String, dynamic>> items = [];
  void dispose() => title.dispose();
}
