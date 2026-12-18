import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/settled_dialog.dart';
import 'workout_history_data.dart';

class MemberExerciseLogScreen extends StatefulWidget {
  const MemberExerciseLogScreen({super.key});

  @override
  State<MemberExerciseLogScreen> createState() => _MemberExerciseLogScreenState();
}

class _MemberExerciseLogScreenState extends State<MemberExerciseLogScreen> {
  final _client = Supabase.instance.client;
  final _search = TextEditingController();
  late Future<List<Map<String, dynamic>>> _exercises;
  late Future<List<Map<String, dynamic>>> _history;
  String _group = 'Tümü';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _exercises = _loadExercises();
    _history = _loadHistory();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _loadExercises() async {
    final rows = await _client.from('exercises')
        .select('id,name,muscle_group,instructions')
        .order('muscle_group')
        .order('name');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> _loadHistory() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return [];
    final rows = await _client.from('workout_logs')
        .select('id,performed_at,set_number,reps,weight,exercises(name,muscle_group),workout_items(exercises(name,muscle_group))')
        .eq('member_id', uid)
        .order('performed_at', ascending: false)
        .limit(40);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> _record(Map<String, dynamic> exercise) async {
    final sets = TextEditingController(text: '1');
    final reps = TextEditingController(text: '10');
    final load = TextEditingController(text: '0');
    final form = GlobalKey<FormState>();
    final accepted = await showSettledDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(exercise['name']?.toString() ?? 'Hareket kaydı'),
        content: Form(
          key: form,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: sets,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Set sayısı'),
              validator: (v) {
                final n = int.tryParse(v ?? '');
                return n == null || n < 1 || n > 20 ? '1–20 arasında sayı gir' : null;
              },
            ),
            TextFormField(
              controller: reps,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Her sette tekrar'),
              validator: (v) {
                final n = int.tryParse(v ?? '');
                return n == null || n < 0 ? 'Geçerli tekrar sayısı gir' : null;
              },
            ),
            TextFormField(
              controller: load,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Ağırlık (kg, kullanmadıysan 0)'),
              validator: (v) {
                final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                return n == null || n < 0 ? 'Geçerli değer gir' : null;
              },
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () {
            if (form.currentState?.validate() == true) Navigator.pop(dialogContext, true);
          }, child: const Text('Kaydet')),
        ],
      ),
    );

    if (accepted == true && mounted) {
      setState(() => _saving = true);
      try {
        final uid = _client.auth.currentUser!.id;
        final count = int.parse(sets.text);
        final repCount = int.parse(reps.text);
        final weight = double.parse(load.text.replaceAll(',', '.'));
        final previous = await _client.from('workout_logs')
            .select('set_number')
            .eq('member_id', uid)
            .eq('exercise_id', exercise['id'])
            .order('performed_at', ascending: false)
            .limit(1);
        var next = previous.isEmpty ? 1 : (previous.first['set_number'] as int) + 1;
        final records = List.generate(count, (_) => {
          'member_id': uid,
          'exercise_id': exercise['id'],
          'workout_item_id': null,
          'set_number': next++,
          'reps': repCount,
          'weight': weight,
        });
        await _client.from('workout_logs').insert(records);
        if (mounted) {
          setState(() => _history = _loadHistory());
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Antrenman kaydın eklendi.')));
        }
      } catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kayıt yapılamadı. Bağlantını ve oturumunu kontrol et.')),
        );
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    }
    sets.dispose();
    reps.dispose();
    load.dispose();
  }

  String _date(Object? raw) {
    final value = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    if (value == null) return 'Tarih yok';
    return '${value.day.toString().padLeft(2, '0')}.${value.month.toString().padLeft(2, '0')}.${value.year} • ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('HAREKET KÜTÜPHANESİ'),
      actions: [IconButton(onPressed: () => setState(() {
        _exercises = _loadExercises();
        _history = _loadHistory();
      }), icon: const Icon(Icons.refresh))],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _exercises,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return const Center(child: Text('Hareket listesi yüklenemedi.'));
        final all = snapshot.data ?? [];
        final groups = all.map((e) => e['muscle_group']?.toString() ?? '').where((e) => e.isNotEmpty).toSet().toList()..sort();
        groups.insert(0, 'Tümü');
        final query = _search.text.trim().toLowerCase();
        final filtered = all.where((e) {
          final matchesGroup = _group == 'Tümü' || e['muscle_group'] == _group;
          final matchesText = query.isEmpty || (e['name']?.toString().toLowerCase().contains(query) ?? false) || (e['muscle_group']?.toString().toLowerCase().contains(query) ?? false);
          return matchesGroup && matchesText;
        }).toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Hareket veya kas grubu ara'),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: groups.map((g) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(label: Text(g), selected: _group == g, onSelected: (_) => setState(() => _group = g)),
                )).toList(),
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: Text('Hareketler', style: Theme.of(context).textTheme.titleLarge)),
              Text('${filtered.length} hareket', style: const TextStyle(color: AppTheme.muted)),
            ]),
            ...filtered.map((exercise) => Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.fitness_center)),
                title: Text(exercise['name']?.toString() ?? 'Egzersiz'),
                subtitle: Text(exercise['muscle_group']?.toString() ?? ''),
                trailing: IconButton(
                  tooltip: 'Antrenmana ekle',
                  onPressed: _saving ? null : () => _record(exercise),
                  icon: const Icon(Icons.add_circle_outline, color: AppTheme.lime),
                ),
                onTap: _saving ? null : () => _record(exercise),
              ),
            )),
            const Divider(height: 32),
            Text('Son antrenman kayıtlarım', style: Theme.of(context).textTheme.titleLarge),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _history,
              builder: (context, history) {
                if (history.connectionState != ConnectionState.done) return const LinearProgressIndicator();
                if (history.hasError) return const ListTile(title: Text('Antrenman geçmişi yüklenemedi.'));
                final rows = history.data ?? [];
                if (rows.isEmpty) return const ListTile(title: Text('Henüz kayıt yok. Bir hareket seçerek başlayabilirsin.'));
                return Column(children: rows.map((row) {
                  final exercise = workoutExercise(row);
                  return ListTile(
                    dense: true,
                    leading: const Icon(Icons.check_circle_outline),
                    title: Text(exercise['name']?.toString() ?? 'Egzersiz'),
                    subtitle: Text('${row['reps']} tekrar • ${row['weight']} kg • Set ${row['set_number']}'),
                    trailing: Text(_date(row['performed_at']), textAlign: TextAlign.end, style: Theme.of(context).textTheme.bodySmall),
                  );
                }).toList());
              },
            ),
          ],
        );
      },
    ),
  );
}
