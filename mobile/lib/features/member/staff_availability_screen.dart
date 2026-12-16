import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class StaffAvailabilityScreen extends StatefulWidget { const StaffAvailabilityScreen({super.key}); @override State<StaffAvailabilityScreen> createState()=>_StaffAvailabilityScreenState(); }
class _StaffAvailabilityScreenState extends State<StaffAvailabilityScreen>{
 late Future<List<Map<String,dynamic>>> _future;
 @override void initState(){super.initState();_load();}
 void _load(){_future=Supabase.instance.client.from('staff_availability').select('staff_id,weekday,starts_at,ends_at,active,public_note,profiles(full_name,role)').eq('active',true).order('weekday').order('starts_at').then((r)=>List<Map<String,dynamic>>.from(r));}
 static const days=['','Pazartesi','Salı','Çarşamba','Perşembe','Cuma','Cumartesi','Pazar'];
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Eğitmen çalışma saatleri'),actions:[IconButton(onPressed:()=>setState(_load),icon:const Icon(Icons.refresh))]),body:FutureBuilder<List<Map<String,dynamic>>>(future:_future,builder:(c,s){if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());if(s.hasError)return const Center(child:Text('Çalışma saatleri yüklenemedi.'));final rows=s.data??[];if(rows.isEmpty)return const Center(child:Text('Henüz yayınlanmış eğitmen saati yok.'));return ListView.separated(padding:const EdgeInsets.all(16),itemCount:rows.length,separatorBuilder:(_,__)=>const SizedBox(height:8),itemBuilder:(c,i){final r=rows[i];final p=r['profiles'] as Map? ?? {};return Card(child:ListTile(leading:const CircleAvatar(child:Icon(Icons.fitness_center)),title:Text(p['full_name']?.toString()??'Eğitmen'),subtitle:Text('${days[(r['weekday'] as int).clamp(1,7)]} • ${r['starts_at'].toString().substring(0,5)}–${r['ends_at'].toString().substring(0,5)}${(r['public_note'] as String?)?.isNotEmpty==true?' • ${r['public_note']}':''}'),trailing:const Chip(label:Text('Aktif'))));}}));}
}
