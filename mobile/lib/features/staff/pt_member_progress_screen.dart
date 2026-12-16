import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PtMemberProgressScreen extends StatefulWidget {
  const PtMemberProgressScreen({super.key,required this.memberId,required this.memberName});
  final String memberId,memberName;
  @override State<PtMemberProgressScreen> createState()=>_PtMemberProgressScreenState();
}
class _PtMemberProgressScreenState extends State<PtMemberProgressScreen>{
  late Future<List<Map<String,dynamic>>> _metrics;
  late Future<List<Map<String,dynamic>>> _logs;
  bool _saving=false;
  @override void initState(){super.initState();_refresh();}
  void _refresh(){_metrics=_loadMetrics();_logs=_loadLogs();}
  Future<List<Map<String,dynamic>>> _loadMetrics() async {
    final rows=await Supabase.instance.client.from('body_metrics').select('id,recorded_at,weight_kg,body_fat_percent,waist_cm,chest_cm,arm_cm,thigh_cm,note')
      .eq('member_id',widget.memberId).order('recorded_at',ascending:false).limit(60);
    return List<Map<String,dynamic>>.from(rows);
  }
  Future<List<Map<String,dynamic>>> _loadLogs() async {
    final rows=await Supabase.instance.client.from('workout_logs').select('performed_at,set_number,reps,weight,exercises(name)')
      .eq('member_id',widget.memberId).order('performed_at',ascending:false).limit(30);
    return List<Map<String,dynamic>>.from(rows);
  }
  Future<void> _addMeasurement() async {
    final weight=TextEditingController(),fat=TextEditingController(),waist=TextEditingController(),chest=TextEditingController(),arm=TextEditingController(),thigh=TextEditingController(),note=TextEditingController();
    final form=GlobalKey<FormState>();
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Yeni gelişim ölçümü'),
      content:Form(key:form,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        _field(weight,'Kilo (kg)'),_field(fat,'Yağ oranı (%)'),_field(waist,'Bel (cm)'),_field(chest,'Göğüs (cm)'),_field(arm,'Kol (cm)'),_field(thigh,'Bacak (cm)'),
        TextFormField(controller:note,maxLines:2,decoration:const InputDecoration(labelText:'Not (isteğe bağlı)')),
      ]))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),FilledButton(onPressed:()=>form.currentState!.validate()?Navigator.pop(ctx,true):null,child:const Text('Kaydet'))],
    ));
    if(ok==true){
      setState(()=>_saving=true);
      try{
        final client=Supabase.instance.client;
        double? num(TextEditingController c)=>c.text.trim().isEmpty?null:double.parse(c.text.replaceAll(',','.'));
        await client.from('body_metrics').insert({
          'member_id':widget.memberId,'recorded_by':client.auth.currentUser!.id,
          'weight_kg':num(weight),'body_fat_percent':num(fat),'waist_cm':num(waist),
          'chest_cm':num(chest),'arm_cm':num(arm),'thigh_cm':num(thigh),'note':note.text.trim(),
        });
        if(mounted)setState(_refresh);
      }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Ölçüm kaydedilemedi. PT atamasını ve Stage 5 migration durumunu kontrol et.')));}
      finally{if(mounted)setState(()=>_saving=false);}
    }
    for(final c in [weight,fat,waist,chest,arm,thigh,note]){c.dispose();}
  }
  Widget _field(TextEditingController c,String label)=>Padding(padding:const EdgeInsets.only(bottom:8),child:TextFormField(controller:c,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:label),validator:(v){if(v==null||v.trim().isEmpty)return null;return double.tryParse(v.replaceAll(',','.'))==null?'Sayı gir':null;}));
  String _date(Object? v){final d=DateTime.tryParse(v as String? ?? '')?.toLocal();return d==null?'Tarih yok':'${d.day}.${d.month}.${d.year}';}
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text('${widget.memberName} • Gelişim takibi'),actions:[IconButton(onPressed:()=>setState(_refresh),icon:const Icon(Icons.refresh))]),
    floatingActionButton:FloatingActionButton.extended(onPressed:_saving?null:_addMeasurement,icon:const Icon(Icons.add_chart),label:const Text('Ölçüm ekle')),
    body:ListView(padding:const EdgeInsets.fromLTRB(16,16,16,90),children:[
      Text('Vücut ölçüm geçmişi',style:Theme.of(context).textTheme.titleLarge),
      const SizedBox(height:8),
      FutureBuilder<List<Map<String,dynamic>>>(future:_metrics,builder:(c,s){
        if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();
        if(s.hasError)return const ListTile(title:Text('Ölçümler yüklenemedi.'));
        final rows=s.data??[];
        if(rows.isEmpty)return const Card(child:ListTile(title:Text('Henüz ölçüm yok.'),subtitle:Text('İlk ölçümü ekleyerek gelişim takibini başlat.')));
        final latest=rows.first;
        final previous=rows.length>1?rows[1]:null;
        final currentWeight=(latest['weight_kg'] as num?)?.toDouble();
        final oldWeight=(previous?['weight_kg'] as num?)?.toDouble();
        final diff=currentWeight!=null&&oldWeight!=null?currentWeight-oldWeight:null;
        return Column(children:[
          if(currentWeight!=null)Card(child:ListTile(leading:const Icon(Icons.monitor_weight_outlined),title:const Text('Son kilo ölçümü'),subtitle:Text('${currentWeight.toStringAsFixed(1)} kg'),trailing:diff==null?null:Text('${diff>0?'+':''}${diff.toStringAsFixed(1)} kg\nönceki ölçüme göre',textAlign:TextAlign.end))),
          ...rows.map((m)=>Card(child:ListTile(
            leading:const Icon(Icons.straighten),
            title:Text(_date(m['recorded_at'])),
            subtitle:Text([
              if(m['weight_kg']!=null)'Kilo: ${m['weight_kg']} kg',
              if(m['body_fat_percent']!=null)'Yağ: ${m['body_fat_percent']}%',
              if(m['waist_cm']!=null)'Bel: ${m['waist_cm']} cm',
              if(m['chest_cm']!=null)'Göğüs: ${m['chest_cm']} cm',
              if(m['arm_cm']!=null)'Kol: ${m['arm_cm']} cm',
              if(m['thigh_cm']!=null)'Bacak: ${m['thigh_cm']} cm',
              if((m['note'] as String? ?? '').isNotEmpty)m['note'],
            ].join(' • ')),
          ))),
        ]);
      }),
      const SizedBox(height:20),
      Text('Antrenman performansı',style:Theme.of(context).textTheme.titleLarge),
      const SizedBox(height:8),
      FutureBuilder<List<Map<String,dynamic>>>(future:_logs,builder:(c,s){
        if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();
        if(s.hasError)return const ListTile(title:Text('Antrenman kayıtları yüklenemedi.'));
        final rows=s.data??[];
        if(rows.isEmpty)return const Card(child:ListTile(title:Text('Henüz antrenman kaydı yok.')));
        return Column(children:rows.map((r){final ex=r['exercises'] as Map? ?? {};return Card(child:ListTile(
          leading:const Icon(Icons.fitness_center),
          title:Text(ex['name'] as String? ?? 'Egzersiz'),
          subtitle:Text('${r['reps']} tekrar • ${r['weight']} kg • Set ${r['set_number']}'),
          trailing:Text(_date(r['performed_at'])),
        ));}).toList());
      }),
    ]),
  );
}
