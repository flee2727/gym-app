import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MemberSharedActivityScreen extends StatefulWidget {
  const MemberSharedActivityScreen({super.key,required this.memberId,required this.memberName});
  final String memberId,memberName;
  @override State<MemberSharedActivityScreen> createState()=>_MemberSharedActivityScreenState();
}
class _MemberSharedActivityScreenState extends State<MemberSharedActivityScreen>{
  late Future<List<Map<String,dynamic>>> _records;
  @override void initState(){super.initState();_records=_load();}
  Future<List<Map<String,dynamic>>> _load()async=>List<Map<String,dynamic>>.from(await Supabase.instance.client.from('shared_daily_activity').select('activity_date,steps').eq('member_id',widget.memberId).order('activity_date',ascending:false).limit(30).timeout(const Duration(seconds:15)));
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text('${widget.memberName} • Aktivite'),actions:[IconButton(tooltip:'Yenile',onPressed:()=>setState(()=>_records=_load()),icon:const Icon(Icons.refresh))]),body:FutureBuilder<List<Map<String,dynamic>>>(future:_records,builder:(context,snapshot){
    if(snapshot.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
    if(snapshot.hasError)return Center(child:TextButton(onPressed:()=>setState(()=>_records=_load()),child:const Text('Kayıtları tekrar yükle')));
    final rows=snapshot.data??[];
    return ListView(padding:const EdgeInsets.all(16),children:[Text('Üyenin paylaştığı aktiviteler',style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:6),const Text('Yalnızca açık izinle paylaşılmış kayıtlar gösterilir.'),if(rows.isEmpty)const Card(child:ListTile(title:Text('Paylaşılan aktivite kaydı bulunmuyor.'))),for(final row in rows)Card(child:ListTile(leading:const Icon(Icons.directions_walk),title:Text('${row['activity_date']}'),trailing:Text('${row['steps']} adım')))]);
  }));
}
