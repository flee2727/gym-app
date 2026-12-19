import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/settled_dialog.dart';

class PtMemberProgressScreen extends StatefulWidget {
  const PtMemberProgressScreen({super.key,required this.memberId,required this.memberName,this.showWorkoutHistory=true});
  final String memberId,memberName;
  final bool showWorkoutHistory;
  @override State<PtMemberProgressScreen> createState()=>_PtMemberProgressScreenState();
}
class _PtMemberProgressScreenState extends State<PtMemberProgressScreen>{
  late Future<List<Map<String,dynamic>>> _metrics;
  late Future<List<Map<String,dynamic>>> _logs;
  late Future<bool> _allowed;
  bool _saving=false;
  @override void initState(){super.initState();_refresh();}
  void _refresh(){_allowed=_loadAllowed().catchError((_)=>false);_metrics=_allowed.then((allowed)=>allowed?_loadMetrics():<Map<String,dynamic>>[]);_logs=widget.showWorkoutHistory?_loadLogs():Future.value([]);}
  Future<bool> _loadAllowed()async {final row=await Supabase.instance.client.from('measurement_consent').select('allowed').eq('member_id',widget.memberId).maybeSingle();return row?['allowed']==true;}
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
    if(_saving)return;
    try{if(!await _loadAllowed()||!mounted)return;}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Ölçüm izni doğrulanamadı.')));return;}
    final weight=TextEditingController(),fat=TextEditingController(),waist=TextEditingController(),chest=TextEditingController(),arm=TextEditingController(),thigh=TextEditingController(),note=TextEditingController();
    final form=GlobalKey<FormState>();
    final ok=await showSettledDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Yeni gelişim ölçümü'),
      content:Form(key:form,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        _field(weight,'Kilo (kg)'),_field(fat,'Yağ oranı (%)'),_field(waist,'Bel (cm)'),_field(chest,'Göğüs (cm)'),_field(arm,'Kol (cm)'),_field(thigh,'Bacak (cm)'),
        TextFormField(controller:note,maxLines:2,decoration:const InputDecoration(labelText:'Not (isteğe bağlı)')),
      ]))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),FilledButton(onPressed:()=>form.currentState!.validate()?Navigator.pop(ctx,true):null,child:const Text('Kaydet'))],
    ));
    if(ok==true&&mounted){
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
      }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Ölçüm kaydedilemedi. Danışanın doğrulanmış yetişkin hesabı ve paylaşım izni bulunmalı.')));}
      finally{if(mounted)setState(()=>_saving=false);}
    }
    for(final c in [weight,fat,waist,chest,arm,thigh,note]){c.dispose();}
  }
  Widget _field(TextEditingController c,String label)=>Padding(padding:const EdgeInsets.only(bottom:8),child:TextFormField(controller:c,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:label),validator:(v){if(v==null||v.trim().isEmpty)return null;return double.tryParse(v.replaceAll(',','.'))==null?'Sayı gir':null;}));
  String _date(Object? v){final d=DateTime.tryParse(v as String? ?? '')?.toLocal();return d==null?'Tarih yok':'${d.day}.${d.month}.${d.year}';}
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text('${widget.memberName} • Gelişim takibi'),actions:[IconButton(onPressed:()=>setState(_refresh),icon:const Icon(Icons.refresh))]),
    floatingActionButton:FutureBuilder<bool>(future:_allowed,builder:(context,snapshot)=>snapshot.data==true?FloatingActionButton.extended(onPressed:_saving?null:_addMeasurement,icon:const Icon(Icons.add),label:const Text('Ölçüm ekle')):const SizedBox.shrink()),
    body:ListView(padding:const EdgeInsets.fromLTRB(16,16,16,90),children:[
      Text('Vücut ölçüm geçmişi',style:Theme.of(context).textTheme.titleLarge),
      const SizedBox(height:8),
      FutureBuilder<bool>(future:_allowed,builder:(c,permission){
        if(permission.connectionState!=ConnectionState.done)return const LinearProgressIndicator();
        if(permission.data!=true)return const Card(child:ListTile(title:Text('Ölçüm paylaşımı etkin değil.'),subtitle:Text('Yalnızca doğrulanmış yetişkin üyelerin açık izniyle kullanılabilir.')));
        return FutureBuilder<List<Map<String,dynamic>>>(future:_metrics,builder:(c,s){
        if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();
        if(s.hasError)return const ListTile(title:Text('Ölçümler yüklenemedi.'));
        final rows=s.data??[];
        if(rows.isEmpty)return const Card(child:ListTile(title:Text('Henüz ölçüm yok.'),subtitle:Text('İlk ölçümü ekleyerek gelişim takibini başlat.')));
        return Column(children:[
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
      });}),
      if(widget.showWorkoutHistory)...[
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
      }),],
    ]),
  );
}
