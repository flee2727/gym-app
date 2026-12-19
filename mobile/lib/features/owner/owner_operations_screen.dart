import 'package:flutter/material.dart';
import '../../core/widgets/settled_dialog.dart';
import '../../core/theme/app_theme.dart';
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
    _freezes=c.from('freeze_requests').select('id,member_id,starts_on,ends_on,reason,status,member:profiles!freeze_requests_member_id_fkey(full_name)').eq('status','pending').order('created_at').then((r)=>List<Map<String,dynamic>>.from(r));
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
    final ok=await showSettledDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Yeni duyuru'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:title,decoration:const InputDecoration(labelText:'Başlık')),TextField(controller:body,maxLines:4,decoration:const InputDecoration(labelText:'Duyuru metni'))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Yayınla'))]));
    if(ok==true&&title.text.trim().isNotEmpty&&body.text.trim().isNotEmpty){
      try{await Supabase.instance.client.from('announcements').insert({'title':title.text.trim(),'body':body.text.trim(),'published':true,'published_at':DateTime.now().toIso8601String(),'created_by':Supabase.instance.client.auth.currentUser!.id});if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Duyuru yayınlandı.')));}
      catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Duyuru yayınlanamadı.')));}
    }
    title.dispose();body.dispose();
  }

  Widget _toolSection(String title, String subtitle, List<Widget> tiles) => Card(
    margin: const EdgeInsets.only(bottom: 14),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
        const SizedBox(height: 3),
        Text(subtitle, style: const TextStyle(fontSize: 12, color: AppTheme.muted)),
        const SizedBox(height: 8),
        ...tiles,
      ]),
    ),
  );

  Widget _toolTile(IconData icon, String title, String subtitle, VoidCallback onTap) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Container(
      width: 42, height: 42,
      decoration: BoxDecoration(color: AppTheme.panelRaised, borderRadius: BorderRadius.circular(13)),
      child: Icon(icon, color: Colors.white),
    ),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
    subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );

  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Row(children:[Icon(Icons.bolt,color:AppTheme.lime),SizedBox(width:8),Text('OPERASYON MERKEZİ',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:.5))]),actions:[IconButton(onPressed:()=>setState(_refresh),icon:const Icon(Icons.refresh))]),body:ListView(padding:const EdgeInsets.fromLTRB(18,16,18,28),children:[
    Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(gradient:const LinearGradient(colors:[AppTheme.panelRaised,AppTheme.navy]),borderRadius:BorderRadius.circular(22),border:Border.all(color:AppTheme.lime.withValues(alpha:.25))),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('YÖNETİM PANELİ',style:TextStyle(color:AppTheme.lime,fontSize:11,fontWeight:FontWeight.w800,letterSpacing:1.5)),SizedBox(height:7),Text('Salon operasyonlarını tek yerden yönet.',style:TextStyle(fontSize:19,fontWeight:FontWeight.w800))]),),
    const SizedBox(height:14),
    Column(children: [
      _toolSection('Üye ve üyelik', 'Üyelik paketlerini ve üye gelişimini yönet.', [
        _toolTile(Icons.card_membership, 'Üyelik ve paketler', 'Paket oluştur, üyelik tanımla veya sonlandır.', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OwnerMembershipScreen()))),
        _toolTile(Icons.insights, 'Üye takibi', 'Üyelerin ilerleme ve katılım bilgileri.', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OwnerInsightsScreen()))),
      ]),
      _toolSection('Ders ve katılım', 'Grup dersleri ve günlük katılım işlemleri.', [
        _toolTile(Icons.event, 'Grup dersleri', 'Ders planla ve kontenjanları düzenle.', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GroupClassesScreen()))),
        _toolTile(Icons.fact_check, 'Katılım takibi', 'Ders katılımlarını görüntüle.', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GroupAttendanceScreen()))),
      ]),
      _toolSection('Personel yönetimi', 'Ekip, danışan atamaları ve vardiyalar.', [
        _toolTile(Icons.badge, 'Personel ve danışan atamaları', 'PT ve diyetisyen sorumluluklarını yönet.', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OwnerStaffManagementScreen()))),
        _toolTile(Icons.event_available, 'Vardiya ve izin yönetimi', 'Çalışma saatlerini ve izinleri düzenle.', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OwnerStaffShiftsScreen()))),
      ]),
      _toolSection('Salon ve raporlama', 'Salon bilgileri, duyurular ve operasyon özeti.', [
        _toolTile(Icons.tune, 'Salon ayarları', 'Salon iletişim ve kapasite ayarları.', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OwnerGymSettingsScreen()))),
        _toolTile(Icons.analytics, 'Günlük operasyon raporları', 'Günlük faaliyetleri incele.', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OperationsReportsScreen()))),
        _toolTile(Icons.campaign, 'Duyuru yayınla', 'Üyelere salon duyurusu gönder.', _createAnnouncement),
      ]),
    ]),
    const Divider(height:32),Text('Dondurma talepleri',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
    FutureBuilder<List<Map<String,dynamic>>>(future:_freezes,builder:(c,s){if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();if(s.hasError)return ListTile(title:const Text('Dondurma talepleri yüklenemedi.'),subtitle:Text('${s.error}'));final rows=s.data??[];if(rows.isEmpty)return const ListTile(title:Text('Bekleyen talep yok.'));return Column(children:rows.map((r){final p=r['member'] as Map? ?? {};return Card(child:ListTile(title:Text(p['full_name'] as String? ?? 'Üye'),subtitle:Text('${r['starts_on']} – ${r['ends_on']}\n${r['reason']??''}'),isThreeLine:true,trailing:PopupMenuButton<String>(enabled:!_busy,onSelected:(v)=>_freeze(r['id'] as String,v),itemBuilder:(_)=>const [PopupMenuItem(value:'approved',child:Text('Onayla')),PopupMenuItem(value:'rejected',child:Text('Reddet'))])));}).toList());}),
    const Divider(height:32),Text('Öneri ve şikâyetler',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
    FutureBuilder<List<Map<String,dynamic>>>(future:_complaints,builder:(c,s){if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();final rows=s.data??[];if(rows.isEmpty)return const ListTile(title:Text('Açık kayıt yok.'));return Column(children:rows.map((r){final p=r['profiles'] as Map? ?? {};return Card(child:ListTile(title:Text(r['subject'] as String),subtitle:Text('${p['full_name']??'Üye'} • ${r['message']}'),isThreeLine:true,trailing:PopupMenuButton<String>(enabled:!_busy,onSelected:(v)=>_complaint(r['id'] as String,v),itemBuilder:(_)=>const [PopupMenuItem(value:'in_progress',child:Text('İşleme al')),PopupMenuItem(value:'resolved',child:Text('Çözüldü')),PopupMenuItem(value:'closed',child:Text('Kapat'))])));}).toList());}),
    const Divider(height:32),Text('Grup dersleri',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
    FutureBuilder<List<Map<String,dynamic>>>(future:_classes,builder:(c,s){if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();final rows=s.data??[];return Column(children:rows.map((r)=>ListTile(leading:const Icon(Icons.groups),title:Text(r['title'] as String),subtitle:Text('${r['starts_at']} • Kontenjan ${r['capacity']}'),trailing:Text(r['active']==true?'Aktif':'Pasif'))).toList());}),
  ]));
}
