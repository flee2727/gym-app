import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/mix4_ui.dart';
import '../../core/widgets/settled_dialog.dart';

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
    String? selected;
    String search = '';
    final sets = TextEditingController(text: '3');
    final reps = TextEditingController(text: '10-12');
    final weight = TextEditingController();
    final rest = TextEditingController(text: '90');
    final notes = TextEditingController();
    final ok = await showSettledDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
      title: const Text('Egzersiz ekle'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
          decoration: const InputDecoration(labelText: 'Hareket veya kas grubu ara', prefixIcon: Icon(Icons.search)),
          onChanged: (value) => refresh(() => search = value.trim().toLowerCase()),
        ),
        DropdownButtonFormField<String>(
          value: selected, isExpanded: true,
          hint: const Text('Katalogdan hareket seç'),
          decoration: const InputDecoration(labelText: 'Egzersiz'),
          items: exercises.where((e) => e['id'] == selected || '${e['name']} ${e['muscle_group']}'.toLowerCase().contains(search)).map((e) => DropdownMenuItem(value: e['id'] as String, child: Text('${e['name']} • ${e['muscle_group']}', overflow: TextOverflow.ellipsis))).toList(),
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
        FilledButton(onPressed: selected == null ? null : () => Navigator.pop(ctx, true), child: const Text('Güne ekle')),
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

      await _client.rpc('create_individual_workout_program', params: {
        'target_member': widget.memberId,
        'program_name': _name.text.trim(),
        'program_start': DateTime.now().toIso8601String().substring(0, 10),
        'program_days': payload,
      });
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
    appBar: mix4AppBar(
      title: 'Kişisel program',
      eyebrow: widget.memberName,
      icon: Icons.fitness_center_rounded,
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _exercises,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return const Mix4EmptyState(icon: Icons.cloud_off_rounded, title: 'Egzersiz kataloğu yüklenemedi', message: 'Bağlantını kontrol edip yeniden dene.');
        final exercises = snapshot.data ?? [];
        return ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 28), children: [
          Mix4PageHeader(
            eyebrow: 'PT · PROGRAM',
            title: 'Yeni program',
            subtitle: 'Program yalnızca bu danışana atanır. Günleri ve egzersizleri birlikte planla.',
            trailing: Mix4Badge(label: '${_days.length} GÜN'),
          ),
          const SizedBox(height: 16),
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Mix4SectionTitle(title: 'Program bilgisi'),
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
