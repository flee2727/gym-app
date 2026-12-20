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
import '../../core/theme/app_theme.dart';
import '../../core/widgets/mix4_ui.dart';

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
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: mix4AppBar(
      title: 'Operasyon',
      eyebrow: 'SALON SAHİBİ',
      icon: Icons.admin_panel_settings_outlined,
      actions: [IconButton(onPressed: () => setState(_refresh), icon: const Icon(Icons.refresh_rounded))],
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
      children: [
        const Mix4PageHeader(
          eyebrow: 'YÖNETİM MERKEZİ',
          title: 'Operasyon',
          subtitle: 'Salonun günlük işlerini tek ekrandan yönet.',
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GroupClassesScreen())),
              icon: const Icon(Icons.event_rounded),
              label: const Text('Grup dersleri'),
            ),
            OutlinedButton.icon(
              onPressed: _createAnnouncement,
              icon: const Icon(Icons.campaign_outlined),
              label: const Text('Duyuru yayınla'),
            ),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OwnerMembershipScreen())),
              icon: const Icon(Icons.card_membership_rounded),
              label: const Text('Üyelik ve paketler'),
            ),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OwnerInsightsScreen())),
              icon: const Icon(Icons.insights_rounded),
              label: const Text('Üye takibi'),
            ),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OwnerStaffManagementScreen())),
              icon: const Icon(Icons.badge_outlined),
              label: const Text('Personel atamaları'),
            ),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OwnerStaffShiftsScreen())),
              icon: const Icon(Icons.event_available_outlined),
              label: const Text('Vardiya ve izinler'),
            ),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OwnerGymSettingsScreen())),
              icon: const Icon(Icons.tune_rounded),
              label: const Text('Salon ayarları'),
            ),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GroupAttendanceScreen())),
              icon: const Icon(Icons.fact_check_outlined),
              label: const Text('Ders katılımı'),
            ),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OperationsReportsScreen())),
              icon: const Icon(Icons.analytics_outlined),
              label: const Text('Günlük raporlar'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        const Mix4SectionTitle(title: 'Dondurma talepleri'),
        const SizedBox(height: 9),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _freezes,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) return const LinearProgressIndicator(minHeight: 2);
            final rows = s.data ?? [];
            if (rows.isEmpty) return const _EmptyRow(icon: Icons.pause_circle_outline_rounded, text: 'Bekleyen dondurma talebi yok.');
            return Column(
              children: rows.map((r) {
                final p = r['profiles'] as Map? ?? {};
                return Card(
                  child: ListTile(
                    leading: const Mix4IconBadge(icon: Icons.pause_circle_outline_rounded, color: Color(0xFFFFB84D)),
                    title: Text(p['full_name'] as String? ?? 'Üye'),
                    subtitle: Text('${r['starts_on']} – ${r['ends_on']}\n${r['reason'] ?? ''}'),
                    isThreeLine: true,
                    trailing: PopupMenuButton<String>(
                      enabled: !_busy,
                      onSelected: (v) => _freeze(r['id'] as String, v),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'approved', child: Text('Onayla')),
                        PopupMenuItem(value: 'rejected', child: Text('Reddet')),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
        const SizedBox(height: 22),
        const Mix4SectionTitle(title: 'Öneri ve şikâyetler'),
        const SizedBox(height: 9),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _complaints,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) return const LinearProgressIndicator(minHeight: 2);
            final rows = s.data ?? [];
            if (rows.isEmpty) return const _EmptyRow(icon: Icons.forum_outlined, text: 'Açık kayıt yok.');
            return Column(
              children: rows.map((r) {
                final p = r['profiles'] as Map? ?? {};
                return Card(
                  child: ListTile(
                    leading: const Mix4IconBadge(icon: Icons.forum_outlined, color: AppTheme.blue),
                    title: Text(r['subject'] as String),
                    subtitle: Text('${p['full_name'] ?? 'Üye'} • ${r['message']}'),
                    isThreeLine: true,
                    trailing: PopupMenuButton<String>(
                      enabled: !_busy,
                      onSelected: (v) => _complaint(r['id'] as String, v),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'in_progress', child: Text('İşleme al')),
                        PopupMenuItem(value: 'resolved', child: Text('Çözüldü')),
                        PopupMenuItem(value: 'closed', child: Text('Kapat')),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
        const SizedBox(height: 22),
        const Mix4SectionTitle(title: 'Grup dersleri'),
        const SizedBox(height: 9),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _classes,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) return const LinearProgressIndicator(minHeight: 2);
            final rows = s.data ?? [];
            if (rows.isEmpty) return const _EmptyRow(icon: Icons.groups_outlined, text: 'Henüz grup dersi yok.');
            return Column(
              children: rows.map((r) => Card(
                child: ListTile(
                  leading: const Mix4IconBadge(icon: Icons.groups_rounded),
                  title: Text(r['title'] as String),
                  subtitle: Text('${r['starts_at']} • Kontenjan ${r['capacity']}'),
                  trailing: Mix4Badge(
                    label: r['active'] == true ? 'Yayında' : 'Pasif',
                    color: r['active'] == true ? AppTheme.lime : AppTheme.muted,
                  ),
                ),
              )).toList(),
            );
          },
        ),
      ],
    ),
  );
}

class _EmptyRow extends StatelessWidget {
  const _EmptyRow({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: AppTheme.panel,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppTheme.line),
    ),
    child: Row(
      children: [
        Icon(icon, color: AppTheme.muted, size: 18),
        const SizedBox(width: 9),
        Text(text, style: const TextStyle(color: AppTheme.muted, fontSize: 11)),
      ],
    ),
  );
}
