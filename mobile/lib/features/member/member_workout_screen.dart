import 'program_period.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MemberWorkoutScreen extends StatefulWidget {
  const MemberWorkoutScreen({super.key});
  @override
  State<MemberWorkoutScreen> createState() => _MemberWorkoutScreenState();
}
class _MemberWorkoutScreenState extends State<MemberWorkoutScreen> {
  late Future<List<Map<String, dynamic>>> _programs;
  bool _saving = false;
  @override
  void initState() { super.initState(); _programs = _loadPrograms(); }
  Future<List<Map<String, dynamic>>> _loadPrograms() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    final programs = await client.from('workout_programs').select('id,name,starts_on,active,created_at')
      .eq('member_id', uid).eq('active', true).order('created_at', ascending: false);
    final result = <Map<String, dynamic>>[];
    for (final p in programs) {
      final days = await client.from('workout_days').select('id,title,day_number,workout_items(id,exercise_id,target_sets,target_reps,target_weight,notes,exercises(name,muscle_group))')
        .eq('program_id', p['id']).order('day_number');
      result.add({...p, 'days': days});
    }
    return result;
  }
  Future<void> _logSet(Map<String,dynamic> item) async {
    final reps = TextEditingController(text: '10');
    final weight = TextEditingController(text: '0');
    final form = GlobalKey<FormState>();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text('${(item['exercises'] as Map?)?['name'] ?? 'Egzersiz'} kaydı'),
      content: Form(key: form, child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextFormField(controller: reps, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Tekrar'), validator: (v) => int.tryParse(v ?? '') == null ? 'Geçerli tekrar gir' : null),
        TextFormField(controller: weight, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Ağırlık (kg)'), validator: (v) => double.tryParse((v ?? '').replaceAll(',', '.')) == null ? 'Geçerli ağırlık gir' : null),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx,false), child: const Text('Vazgeç')), FilledButton(onPressed: () { if(form.currentState!.validate()) Navigator.pop(ctx,true); }, child: const Text('Kaydet'))],
    ));
    if (ok == true) {
      setState(() => _saving = true);
      try {
        final client = Supabase.instance.client;
        final uid = client.auth.currentUser!.id;
        final existing = await client.from('workout_logs').select('set_number')
          .eq('member_id',uid).eq('workout_item_id',item['id']).order('set_number',ascending:false).limit(1);
        final next = existing.isEmpty ? 1 : (existing.first['set_number'] as int)+1;
        await client.from('workout_logs').insert({'member_id':uid,'workout_item_id':item['id'],'exercise_id':item['exercise_id'],'set_number':next,'reps':int.parse(reps.text),'weight':double.parse(weight.text.replaceAll(',','.'))});
        if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Set kaydedildi.')));
      } catch (_) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kayıt yapılamadı. Program ve bağlantıyı kontrol et.'))); }
      finally { if(mounted) setState(() => _saving=false); }
    }
    reps.dispose(); weight.dispose();
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Row(children: [Icon(Icons.bolt, color: AppTheme.lime), SizedBox(width: 8), Text('ANTRENMANIM', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .6))]), actions: [IconButton(onPressed: () => setState(()=>_programs=_loadPrograms()), icon: const Icon(Icons.refresh))]),
    body: FutureBuilder<List<Map<String,dynamic>>>(future:_programs,builder:(context,s){
      if(s.connectionState!=ConnectionState.done) return const Center(child:CircularProgressIndicator());
      if(s.hasError) return const Center(child:Text('Programlar yüklenemedi.'));
      final programs=s.data??[];
      if(programs.isEmpty) return const Center(child:Padding(padding:EdgeInsets.all(24),child:Text('Henüz aktif antrenman programın yok. PT eğitmenin program atadığında burada görünecek.')));
      return ListView(padding:const EdgeInsets.fromLTRB(18,16,18,28),children:[
        const Text('PROGRAMLARIN',style:TextStyle(color:AppTheme.lime,fontWeight:FontWeight.w800,letterSpacing:1.5,fontSize:11)),
        const SizedBox(height:10),
        ...programs.map((p)=>Card(child:ExpansionTile(
        leading:CircleAvatar(backgroundColor:AppTheme.lime.withValues(alpha:.13),child:const Icon(Icons.fitness_center,color:AppTheme.lime)),title:Text(p['name'] as String),
        subtitle: Text(programPeriodLabel(p) ?? programPeriodStatus(p)),
        children:(p['days'] as List).map<Widget>((day)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          ListTile(title:Text(day['title'] as String,style:const TextStyle(fontWeight:FontWeight.bold))),
          ...(day['workout_items'] as List).map<Widget>((raw){
            final item=Map<String,dynamic>.from(raw as Map);
            final exercise=item['exercises'] as Map? ?? {};
            return ListTile(leading:const Icon(Icons.sports_gymnastics),title:Text(exercise['name'] as String? ?? 'Egzersiz'),subtitle:Text('${item['target_sets']} set • ${item['target_reps']} tekrar${item['target_weight'] == null ? '' : ' • ${item['target_weight']} kg'}${(item['notes'] as String? ?? '').isEmpty ? '' : '\n${item['notes']}'}'),trailing:IconButton(onPressed:_saving?null:()=>_logSet(item),icon:const Icon(Icons.add_task,color:AppTheme.lime),tooltip:'Set kaydet'));
          }),
        ])).toList(),
      ))).toList()]);
    }),
  );
}
