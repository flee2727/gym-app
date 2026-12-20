import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'owner_membership_screen.dart';
import 'owner_insights_screen.dart';
import 'owner_staff_management_screen.dart';
import 'owner_gym_settings_screen.dart';
import '../staff/group_attendance_screen.dart';
import 'group_classes_screen.dart';
import 'owner_staff_shifts_screen.dart';
import 'operations_reports_screen.dart';

class OwnerOperationsScreen extends StatefulWidget {
  const OwnerOperationsScreen({super.key});
  @override State<OwnerOperationsScreen> createState()=>_OwnerOperationsScreenState();
}
class _OwnerOperationsScreenState extends State<OwnerOperationsScreen>{
  late Future<List<Map<String,dynamic>>> _freezes;
  late Future<List<Map<String,dynamic>>> _complaints;
  late Future<List<Map<String,dynamic>>> _classes;
  bool _busy=false;
  @override void initState(){super.initState();_refresh();}
  void _refresh(){
    final c=Supabase.instance.client;
    _freezes=c.from('freeze_requests').select('id,member_id,starts_on,ends_on,reason,status,profiles(full_name)').eq('status','pending').order('created_at').then((r)=>List<Map<String,dynamic>>.from(r));
    _complaints=c.from('complaints').select('id,member_id,subject,message,status,profiles(full_name)').neq('status','resolved').order('created_at',ascending:false).then((r)=>List<Map<String,dynamic>>.from(r));
    _classes=c.from('group_classes').select('id,title,starts_at,capacity,active').order('starts_at',ascending:false).limit(30).then((r)=>List<Map<String,dynamic>>.from(r));
  }
  Future<void> _freeze(String id,String status)async{
    setState(()=>_busy=true);
    try{await Supabase.instance.client.rpc('owner_review_freeze_request',params:{'target_request':id,'approve_request':status=='approved'});if(mounted)setState(_refresh);}
    catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Talep güncellenemedi.')));}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _complaint(String id,String status)async{
    setState(()=>_busy=true);
    try{await Supabase.instance.client.from('complaints').update({'status':status}).eq('id',id);if(mounted)setState(_refresh);}
    catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Kayıt güncellenemedi.')));}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _createAnnouncement()async{
    final title=TextEditingController();final body=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Yeni duyuru'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:title,decoration:const InputDecoration(labelText:'Başlık')),TextField(controller:body,maxLines:4,decoration:const InputDecoration(labelText:'Duyuru metni'))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Yayınla'))]));
    if(ok==true&&title.text.trim().isNotEmpty&&body.text.trim().isNotEmpty){
      try{await Supabase.instance.client.from('announcements').insert({'title':title.text.trim(),'body':body.text.trim(),'published':true,'published_at':DateTime.now().toUtc().toIso8601String(),'created_by':Supabase.instance.client.auth.currentUser!.id});if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Duyuru yayınlandı.')));}
      catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Duyuru yayınlanamadı.')));}
    }
    title.dispose();body.dispose();
  }
  Future<void> _createClass()async{
    final title=TextEditingController();final desc=TextEditingController();final cap=TextEditingController(text:'20');
    DateTime starts=DateTime.now().add(const Duration(days:1));starts=DateTime(starts.year,starts.month,starts.day,18);
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(title:const Text('Grup dersi planla'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextField(controller:title,decoration:const InputDecoration(labelText:'Ders adı')),
      TextField(controller:desc,decoration:const InputDecoration(labelText:'Açıklama')),
      TextField(controller:cap,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Kontenjan')),
      ListTile(title:const Text('Başlangıç'),subtitle:Text(starts.toString()),onTap:()async{final d=await showDatePicker(context:ctx,firstDate:DateTime.now(),lastDate:DateTime.now().add(const Duration(days:365)),initialDate:starts);if(d!=null){final t=await showTimePicker(context:ctx,initialTime:TimeOfDay.fromDateTime(starts));if(t!=null)setDialog(()=>starts=DateTime(d.year,d.month,d.day,t.hour,t.minute));}}),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Oluştur'))])));
    if(ok==true&&title.text.trim().isNotEmpty&&int.tryParse(cap.text)!=null){
      try{await Supabase.instance.client.from('group_classes').insert({'title':title.text.trim(),'description':desc.text.trim(),'starts_at':starts.toUtc().toIso8601String(),'ends_at':starts.add(const Duration(hours:1)).toUtc().toIso8601String(),'capacity':int.parse(cap.text),'active':true});if(mounted)setState(_refresh);}
      catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Ders oluşturulamadı. Kontenjanı kontrol et.')));}
    }
    title.dispose();desc.dispose();cap.dispose();
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Row(children:[Icon(Icons.bolt,color:Color(0xFFA6FF00)),SizedBox(width:8),Text('OPERASYON MERKEZİ',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:.5))]),actions:[IconButton(onPressed:()=>setState(_refresh),icon:const Icon(Icons.refresh))]),body:ListView(padding:const EdgeInsets.fromLTRB(18,16,18,28),children:[
    Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF263B50),Color(0xFF142236)]),borderRadius:BorderRadius.circular(22),border:Border.all(color:const Color(0xFFA6FF00).withValues(alpha:.25))),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('YÖNETİM PANELİ',style:TextStyle(color:Color(0xFFA6FF00),fontSize:11,fontWeight:FontWeight.w800,letterSpacing:1.5)),SizedBox(height:7),Text('Salon operasyonlarını tek yerden yönet.',style:TextStyle(fontSize:19,fontWeight:FontWeight.w800))]),),
    const SizedBox(height:14),
    Wrap(spacing:8,runSpacing:8,children:[FilledButton.icon(onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const GroupClassesScreen())),icon:const Icon(Icons.event),label:const Text('Grup dersleri')),OutlinedButton.icon(onPressed:_createAnnouncement,icon:const Icon(Icons.campaign),label:const Text('Duyuru yayınla')),OutlinedButton.icon(onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const OwnerMembershipScreen())),icon:const Icon(Icons.card_membership),label:const Text('Üyelik ve paketler')),OutlinedButton.icon(onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const OwnerInsightsScreen())),icon:const Icon(Icons.insights),label:const Text('Üye takibi')),OutlinedButton.icon(onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const OwnerStaffManagementScreen())),icon:const Icon(Icons.badge),label:const Text('Personel / danışan atamaları')),OutlinedButton.icon(onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const OwnerStaffShiftsScreen())),icon:const Icon(Icons.event_available),label:const Text('Vardiya ve izin yönetimi')),OutlinedButton.icon(onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const OwnerGymSettingsScreen())),icon:const Icon(Icons.tune),label:const Text('Salon ayarları')),OutlinedButton.icon(onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const GroupAttendanceScreen())),icon:const Icon(Icons.fact_check),label:const Text('Grup dersi katılım takibi')),OutlinedButton.icon(onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const OperationsReportsScreen())),icon:const Icon(Icons.analytics),label:const Text('Günlük operasyon raporları'))]),
    const Divider(height:32),Text('Dondurma talepleri',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
    FutureBuilder<List<Map<String,dynamic>>>(future:_freezes,builder:(c,s){if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();final rows=s.data??[];if(rows.isEmpty)return const ListTile(title:Text('Bekleyen talep yok.'));return Column(children:rows.map((r){final p=r['profiles'] as Map? ?? {};return Card(child:ListTile(title:Text(p['full_name'] as String? ?? 'Üye'),subtitle:Text('${r['starts_on']} – ${r['ends_on']}\n${r['reason']??''}'),isThreeLine:true,trailing:PopupMenuButton<String>(enabled:!_busy,onSelected:(v)=>_freeze(r['id'] as String,v),itemBuilder:(_)=>const [PopupMenuItem(value:'approved',child:Text('Onayla')),PopupMenuItem(value:'rejected',child:Text('Reddet'))])));}).toList());}),
    const Divider(height:32),Text('Öneri ve şikâyetler',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
    FutureBuilder<List<Map<String,dynamic>>>(future:_complaints,builder:(c,s){if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();final rows=s.data??[];if(rows.isEmpty)return const ListTile(title:Text('Açık kayıt yok.'));return Column(children:rows.map((r){final p=r['profiles'] as Map? ?? {};return Card(child:ListTile(title:Text(r['subject'] as String),subtitle:Text('${p['full_name']??'Üye'} • ${r['message']}'),isThreeLine:true,trailing:PopupMenuButton<String>(enabled:!_busy,onSelected:(v)=>_complaint(r['id'] as String,v),itemBuilder:(_)=>const [PopupMenuItem(value:'in_progress',child:Text('İşleme al')),PopupMenuItem(value:'resolved',child:Text('Çözüldü')),PopupMenuItem(value:'closed',child:Text('Kapat'))])));}).toList());}),
    const Divider(height:32),Text('Grup dersleri',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
    FutureBuilder<List<Map<String,dynamic>>>(future:_classes,builder:(c,s){if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();final rows=s.data??[];return Column(children:rows.map((r)=>ListTile(leading:const Icon(Icons.groups),title:Text(r['title'] as String),subtitle:Text('${r['starts_at']} • Kontenjan ${r['capacity']}'),trailing:Text(r['active']==true?'Aktif':'Pasif'))).toList());}),
  ]));
}
