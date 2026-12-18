import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import 'workout_history_data.dart';

final _profileClient=Supabase.instance.client;
String get _profileUid=>_profileClient.auth.currentUser!.id;
String _profileDate(dynamic value){final d=DateTime.tryParse(value?.toString()??'')?.toLocal();return d==null?'—':'${d.day.toString().padLeft(2,'0')}.${d.month.toString().padLeft(2,'0')}.${d.year}';}
Widget _profileEmpty(IconData icon,String title,String text)=>Center(child:Padding(padding:const EdgeInsets.all(26),child:Column(mainAxisSize:MainAxisSize.min,children:[Icon(icon,color:AppTheme.lime,size:42),const SizedBox(height:14),Text(title,textAlign:TextAlign.center,style:const TextStyle(fontWeight:FontWeight.w900,fontSize:18)),const SizedBox(height:8),Text(text,textAlign:TextAlign.center,style:const TextStyle(color:AppTheme.muted,height:1.4))])));
class MemberWorkoutHistoryTab extends StatelessWidget{
 const MemberWorkoutHistoryTab({super.key});
 Future<List<Map<String,dynamic>>> _load()async{final rows=await _profileClient.from('workout_logs').select('id,exercise_id,workout_item_id,performed_at,reps,set_number,weight,exercises(name,muscle_group),workout_items(exercises(name,muscle_group))').eq('member_id',_profileUid).gte('performed_at',DateTime.now().subtract(const Duration(days:30)).toUtc().toIso8601String()).order('performed_at',ascending:false).limit(1000);return List<Map<String,dynamic>>.from(rows);}
 @override Widget build(BuildContext context)=>FutureBuilder<List<Map<String,dynamic>>>(future:_load(),builder:(context,s){
  if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
  if(s.hasError)return _profileEmpty(Icons.cloud_off,'Geçmiş yüklenemedi','Bağlantını kontrol edip tekrar dene.');
  final rows=s.data??[];if(rows.isEmpty)return _profileEmpty(Icons.fitness_center,'Henüz antrenman kaydı yok','Antrenman programındaki setleri kaydettiğinde hareket, tekrar ve çalışma geçmişin burada görünür.');
  return ListView(padding:const EdgeInsets.all(18),children:[
   Text('Antrenman geçmişim',style:Theme.of(context).textTheme.headlineSmall),
   const SizedBox(height:8),const Text('Son 30 gün · en fazla 1000 kayıt',style:TextStyle(color:AppTheme.muted)),
   for(final day in groupWorkoutHistory(rows).entries) ...[
     const SizedBox(height:16),
     Text(_profileDate(day.value.values.first.first['performed_at']),style:const TextStyle(fontWeight:FontWeight.w800)),
     Card(child:Column(children:[
       for(final sets in day.value.values) ExpansionTile(
         leading:const Icon(Icons.fitness_center,color:AppTheme.lime),
         title:Text(workoutExercise(sets.first)['name']?.toString()??'Egzersiz'),
         subtitle:Text(workoutSetSummary(sets)),
         children:[for(final entry in sets.asMap().entries) ListTile(dense:true,title:Text('Set ${entry.key+1}'),subtitle:Text('${entry.value['reps']??'—'} tekrar'),trailing:Text('${entry.value['weight']??'—'} kg'))],
       ),
     ])),
   ],
  ]);
 });
}
class MemberMeasurementsTab extends StatelessWidget{
 const MemberMeasurementsTab({super.key});
 Future<List<Map<String,dynamic>>> _load()async{final rows=await _profileClient.from('body_metrics').select('recorded_at,weight_kg,body_fat_percent,waist_cm,chest_cm,arm_cm,thigh_cm').eq('member_id',_profileUid).order('recorded_at',ascending:false).limit(30);return List<Map<String,dynamic>>.from(rows);}
 @override Widget build(BuildContext context)=>FutureBuilder<List<Map<String,dynamic>>>(future:_load(),builder:(context,s){
  if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
  if(s.hasError)return _profileEmpty(Icons.cloud_off,'Ölçümler yüklenemedi','Bağlantını kontrol edip tekrar dene.');
  final rows=s.data??[];if(rows.isEmpty)return _profileEmpty(Icons.straighten,'Henüz ölçüm kaydı yok','Salon ekibi bir ölçüm kaydettiğinde geçmişin burada görünür. Bu alan görünüş hedefi veya başkalarıyla kıyaslama oluşturmaz.');
  return ListView(padding:const EdgeInsets.all(18),children:[
   const Text('ÖLÇÜM KAYITLARIM',style:TextStyle(color:AppTheme.lime,fontWeight:FontWeight.w900,letterSpacing:1)),
   const SizedBox(height:6),const Text('Yalnızca kaydedilmiş ölçümlerin görünür. Değerleri hedef veya yarış olarak değerlendirme.',style:TextStyle(color:AppTheme.muted,fontSize:12)),
   ...rows.map((r){final vals=<String>[if(r['weight_kg']!=null)'Ağırlık ${r['weight_kg']} kg',if(r['body_fat_percent']!=null)'Yağ oranı ${r['body_fat_percent']}%',if(r['waist_cm']!=null)'Bel ${r['waist_cm']} cm',if(r['chest_cm']!=null)'Göğüs ${r['chest_cm']} cm',if(r['arm_cm']!=null)'Kol ${r['arm_cm']} cm',if(r['thigh_cm']!=null)'Uyluk ${r['thigh_cm']} cm'];return Container(margin:const EdgeInsets.only(top:10),padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:AppTheme.panel,borderRadius:BorderRadius.circular(18)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(_profileDate(r['recorded_at']),style:const TextStyle(color:AppTheme.lime,fontWeight:FontWeight.w800)),const SizedBox(height:10),Wrap(spacing:14,runSpacing:10,children:vals.map((v)=>Text(v,style:const TextStyle(fontWeight:FontWeight.w700))).toList())]));}),
  ]);
 });
}
class MemberHealthSummaryTab extends StatelessWidget{
 const MemberHealthSummaryTab({super.key});
 Future<Map<String,dynamic>?> _load()async{final row=await _profileClient.from('health_forms').select('submitted_at').eq('member_id',_profileUid).maybeSingle();return row==null?null:Map<String,dynamic>.from(row);}
 @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(18),children:[
  const Text('SAĞLIK VE GÜVENLİK',style:TextStyle(color:AppTheme.lime,fontWeight:FontWeight.w900,letterSpacing:1)),
  const SizedBox(height:10),
  FutureBuilder<Map<String,dynamic>?>(future:_load(),builder:(context,s){
   if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();
   if(s.hasError)return _profileEmpty(Icons.cloud_off,'Form durumu yüklenemedi','Bağlantını kontrol edip tekrar dene.');
   final row=s.data;final submitted=row?['submitted_at']!=null;
   return Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:AppTheme.panel,borderRadius:BorderRadius.circular(18)),child:Row(children:[
    Icon(submitted?Icons.verified_user_outlined:Icons.info_outline,color:AppTheme.lime,size:28),const SizedBox(width:12),
    Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(submitted?'Sağlık formu kaydı mevcut':'Sağlık formu henüz tamamlanmamış',style:const TextStyle(fontWeight:FontWeight.w800)),const SizedBox(height:4),Text(submitted?'Son gönderim: ${_profileDate(row?['submitted_at'])}':'Salonun güvenli antrenman süreci için gerekli formu sana iletmesini iste.',style:const TextStyle(color:AppTheme.muted,fontSize:12))])),
   ]));
  }),
  const SizedBox(height:14),
  Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:AppTheme.panel,borderRadius:BorderRadius.circular(18)),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Text('Sağlık bilgilerinin gizliliği',style:TextStyle(fontWeight:FontWeight.w900)),SizedBox(height:6),
   Text('Form cevapların bu özet ekranda gösterilmez. Sağlık bilgilerine yalnızca yetkili kişiler ve uygulamanın izin kuralları kapsamında erişebilir. Egzersiz sırasında ağrı veya rahatsızlık hissedersen hareketi bırakıp salon görevlisine ve güvendiğin bir yetişkine haber ver.',style:TextStyle(color:AppTheme.muted,height:1.45)),
  ])),
 ]);
}
