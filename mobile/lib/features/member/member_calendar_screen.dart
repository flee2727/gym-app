import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MemberCalendarScreen extends StatefulWidget {
  const MemberCalendarScreen({super.key});
  @override
  State<MemberCalendarScreen> createState()=>_MemberCalendarScreenState();
}
class _MemberCalendarScreenState extends State<MemberCalendarScreen>{
  late Future<List<Map<String,dynamic>>> _classes;
  late Future<List<Map<String,dynamic>>> _bookings;
  bool _busy=false;
  @override void initState(){super.initState();_refresh();}
  void _refresh(){
    final client=Supabase.instance.client;
    final now=DateTime.now().toIso8601String();
    _classes=client.from('group_classes').select('id,title,description,starts_at,ends_at,capacity')
      .eq('active',true).gte('starts_at',now).order('starts_at').limit(50)
      .then((rows)=>List<Map<String,dynamic>>.from(rows));
    _bookings=client.from('class_bookings').select('id,status,group_classes(id,title,starts_at,ends_at)')
      .eq('member_id',client.auth.currentUser!.id).eq('status','booked').order('booked_at',ascending:false)
      .then((rows)=>List<Map<String,dynamic>>.from(rows));
  }
  String _date(dynamic value){
    final d=DateTime.tryParse(value?.toString()??'')?.toLocal();
    if(d==null)return 'Tarih belirtilmedi';
    return '${d.day.toString().padLeft(2,'0')}.${d.month.toString().padLeft(2,'0')}.${d.year} • ${d.hour.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')}';
  }
  Future<void> _book(String classId) async{
    setState(()=>_busy=true);
    try{
      await Supabase.instance.client.from('class_bookings').insert({'class_id':classId,'member_id':Supabase.instance.client.auth.currentUser!.id});
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Ders rezervasyonun oluşturuldu.')));
      if(mounted)setState(_refresh);
    }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Rezervasyon yapılamadı. Kontenjan dolmuş veya zaten kayıtlı olabilirsin.')));}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _cancel(String bookingId) async{
    setState(()=>_busy=true);
    try{
      await Supabase.instance.client.from('class_bookings').update({'status':'cancelled'}).eq('id',bookingId);
      if(mounted)setState(_refresh);
    }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Rezervasyon iptal edilemedi.')));}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Takvim ve dersler'),actions:[IconButton(onPressed:()=>setState(_refresh),icon:const Icon(Icons.refresh))]),
    body:RefreshIndicator(onRefresh:()async=>setState(_refresh),child:ListView(padding:const EdgeInsets.all(16),children:[
      Text('Rezervasyonlarım',style:Theme.of(context).textTheme.titleLarge),
      FutureBuilder<List<Map<String,dynamic>>>(future:_bookings,builder:(c,s){
        if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();
        if(s.hasError)return const ListTile(title:Text('Rezervasyonlar yüklenemedi.'));
        final rows=s.data??[];if(rows.isEmpty)return const Card(child:ListTile(title:Text('Aktif rezervasyonun yok.')));
        return Column(children:rows.map((b){final cls=b['group_classes'] as Map? ?? {};return Card(child:ListTile(
          leading:const Icon(Icons.event_available),title:Text(cls['title'] as String? ?? 'Grup dersi'),
          subtitle:Text(_date(cls['starts_at'])),trailing:IconButton(onPressed:_busy?null:()=>_cancel(b['id'] as String),icon:const Icon(Icons.cancel_outlined),tooltip:'İptal et'),
        ));}).toList());
      }),
      const Divider(height:32),
      Text('Yaklaşan grup dersleri',style:Theme.of(context).textTheme.titleLarge),
      FutureBuilder<List<Map<String,dynamic>>>(future:_classes,builder:(c,s){
        if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
        if(s.hasError)return const ListTile(title:Text('Dersler yüklenemedi.'));
        final rows=s.data??[];if(rows.isEmpty)return const Card(child:ListTile(title:Text('Şu anda planlanmış grup dersi yok.')));
        return Column(children:rows.map((cls)=>Card(child:ListTile(
          leading:const Icon(Icons.groups),title:Text(cls['title'] as String),
          subtitle:Text('${_date(cls['starts_at'])}\n${cls['description']??'Açıklama yok'}'),
          isThreeLine:true,trailing:FilledButton(onPressed:_busy?null:()=>_book(cls['id'] as String),child:const Text('Katıl')),
        ))).toList());
      }),
    ])),
  );
}
