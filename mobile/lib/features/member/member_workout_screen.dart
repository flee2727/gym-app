import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/settled_dialog.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'program_period.dart';

Map<String, List<Map<String, dynamic>>> groupProgramExercises(List<dynamic> items) {
  final sorted = items.map((raw) => Map<String, dynamic>.from(raw as Map)).toList()
    ..sort((a, b) => ((a['sort_order'] as num?) ?? 0).compareTo((b['sort_order'] as num?) ?? 0));
  final groups = <String, List<Map<String, dynamic>>>{};
  for (final item in sorted) {
    final rawGroup = ((item['exercises'] as Map?)?['muscle_group'] as String?)?.trim() ?? '';
    final group = rawGroup.isEmpty ? 'Diğer hareketler' : rawGroup;
    (groups[group] ??= []).add(item);
  }
  return groups;
}

class MemberWorkoutScreen extends StatefulWidget {
  const MemberWorkoutScreen({super.key});
  @override
  State<MemberWorkoutScreen> createState() => _MemberWorkoutScreenState();
}
class _MemberWorkoutScreenState extends State<MemberWorkoutScreen> {
  late Future<List<Map<String, dynamic>>> _programs;
  bool _saving = false;
  Map<String, int> _todaySets = {};
  bool _showArchive = false;
  @override
  void initState() { super.initState(); _programs = _loadPrograms(); }
  Future<List<Map<String, dynamic>>> _loadPrograms() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    final programs = await client.from('workout_programs').select('id,name,starts_on,active,created_at,workout_days(id,title,day_number,workout_items(id,exercise_id,target_sets,target_reps,target_weight,notes,sort_order,exercises(name,muscle_group)))')
      .eq('member_id', uid).order('active', ascending: false).order('created_at', ascending: false).limit(30).timeout(const Duration(seconds: 20));
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = DateTime(now.year, now.month, now.day + 1);
    final logs = await client.from('workout_logs').select('workout_item_id')
      .eq('member_id', uid).gte('performed_at', start.toUtc().toIso8601String())
      .lt('performed_at', end.toUtc().toIso8601String());
    final counts = <String, int>{};
    for (final log in logs) {
      final id = log['workout_item_id'] as String?;
      if (id != null) counts[id] = (counts[id] ?? 0) + 1;
    }
    _todaySets = counts;
    final result = <Map<String, dynamic>>[];
    for (final p in programs) {
      final days = List<Map<String, dynamic>>.from(p['workout_days'] as List)
        ..sort((a, b) => (a['day_number'] as int).compareTo(b['day_number'] as int));
      result.add({...p, 'days': days});
    }
    return result;
  }
  Future<void> _logSet(Map<String,dynamic> item) async {
    final reps = TextEditingController(text: '10');
    final weight = TextEditingController(text: '0');
    final form = GlobalKey<FormState>();
    final ok = await showSettledDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text('${(item['exercises'] as Map?)?['name'] ?? 'Egzersiz'} kaydı'),
      content: Form(key: form, child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextFormField(controller: reps, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Tekrar'), validator: (v) => int.tryParse(v ?? '') == null ? 'Geçerli tekrar gir' : null),
        TextFormField(controller: weight, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Ağırlık (kg)'), validator: (v) => double.tryParse((v ?? '').replaceAll(',', '.')) == null ? 'Geçerli ağırlık gir' : null),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx,false), child: const Text('Vazgeç')), FilledButton(onPressed: () { if(form.currentState!.validate()) Navigator.pop(ctx,true); }, child: const Text('Kaydet'))],
    ));
    if (ok == true && mounted) {
      setState(() => _saving = true);
      try {
        final client = Supabase.instance.client;
        final uid = client.auth.currentUser!.id;
        final existing = await client.from('workout_logs').select('set_number')
          .eq('member_id',uid).eq('workout_item_id',item['id']).order('set_number',ascending:false).limit(1);
        final next = existing.isEmpty ? 1 : (existing.first['set_number'] as int)+1;
        await client.from('workout_logs').insert({'member_id':uid,'workout_item_id':item['id'],'exercise_id':item['exercise_id'],'set_number':next,'reps':int.parse(reps.text),'weight':double.parse(weight.text.replaceAll(',','.'))});
        if (mounted) {
          setState(() {
            final id = item['id'] as String;
            _todaySets[id] = (_todaySets[id] ?? 0) + 1;
          });
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Set kaydedildi.')));
        }
      } catch (_) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kayıt yapılamadı. Program ve bağlantıyı kontrol et.'))); }
      finally { if(mounted) setState(() => _saving=false); }
    }
    reps.dispose(); weight.dispose();
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Row(children: [Icon(Icons.bolt, color: AppTheme.lime), SizedBox(width: 8), Text('ANTRENMANIM', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .6))]), actions: [IconButton(onPressed: () => setState(() { _programs = _loadPrograms(); }), icon: const Icon(Icons.refresh))]),
    body: FutureBuilder<List<Map<String,dynamic>>>(future:_programs,builder:(context,s){
      if(s.connectionState!=ConnectionState.done) return const Center(child:CircularProgressIndicator());
      if(s.hasError) return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [const Text('Programlar yüklenemedi.'), TextButton(onPressed: () => setState(() => _programs = _loadPrograms()), child: const Text('Tekrar dene'))]));
      final allPrograms=s.data??[];
      final programs=allPrograms.where((p) => _showArchive ? programPeriodStatus(p) == 'Arşiv' : programPeriodStatus(p) != 'Arşiv').toList();
      return ListView(padding:const EdgeInsets.fromLTRB(18,16,18,28),children:[
        Text('Aylık antrenman programların', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Wrap(spacing: 8, children: [
          ChoiceChip(label: const Text('Aktif program'), selected: !_showArchive, onSelected: (_) => setState(() => _showArchive = false)),
          ChoiceChip(label: const Text('Geçmiş programlar'), selected: _showArchive, onSelected: (_) => setState(() => _showArchive = true)),
        ]),
        const SizedBox(height:10),
        if (programs.isEmpty) Padding(padding: const EdgeInsets.all(20), child: Text(_showArchive ? 'Geçmiş program bulunmuyor.' : 'Henüz aktif programın yok. Antrenörün program atadığında burada görebilirsin.')),
        ...programs.map((p)=>Card(child:ExpansionTile(
        leading:CircleAvatar(backgroundColor:AppTheme.lime.withValues(alpha:.13),child:const Icon(Icons.fitness_center,color:AppTheme.lime)),title:Text(p['name'] as String),
        initiallyExpanded: !_showArchive,
        subtitle:Text('${programPeriodStatus(p)}${programPeriodLabel(p) == null ? '' : ' • ${programPeriodLabel(p)}'}'),
        children:(p['days'] as List).map<Widget>((day) {
          final groups = groupProgramExercises(day['workout_items'] as List);
          return ExpansionTile(
            title: Text(day['title'] as String, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(groups.keys.join(' • ')),
            children: [
              for (final group in groups.entries) ...[
                Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: Align(alignment: Alignment.centerLeft, child: Text(group.key, style: TextStyle(color: Theme.of(context).colorScheme.secondary, fontWeight: FontWeight.bold)))),
                for (final item in group.value) ListTile(
                  leading: const Icon(Icons.fitness_center),
                  title: Text((item['exercises'] as Map?)?['name'] as String? ?? 'Egzersiz'),
                  subtitle: Text('${item['target_sets']} set • ${item['target_reps']} tekrar${item['target_weight'] == null ? '' : ' • ${item['target_weight']} kg'}${(item['notes'] as String? ?? '').isEmpty ? '' : '\n${item['notes']}'}'),
                  trailing: programPeriodStatus(p) != 'Aktif' ? null : IconButton(onPressed: _saving ? null : () => _logSet(item), icon: Icon((_todaySets[item['id']] ?? 0) >= ((item['target_sets'] as num?)?.toInt() ?? 1) ? Icons.check_circle : Icons.add_task, color: (_todaySets[item['id']] ?? 0) >= ((item['target_sets'] as num?)?.toInt() ?? 1) ? Colors.greenAccent : AppTheme.lime), tooltip: 'Set kaydet'),
                ),
              ],
            ],
          );
        }).toList(),
      ))).toList()]);
    }),
  );
}
