import '../auth/phone_auth_screen.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'member_profile_insights.dart';
import 'membership_countdown.dart';

class MemberProfileScreen extends StatefulWidget {
  const MemberProfileScreen({super.key});
  @override
  State<MemberProfileScreen> createState()=>_MemberProfileScreenState();
}
class _MemberProfileScreenState extends State<MemberProfileScreen>{
  late Future<Map<String,dynamic>> _profile;
  late Future<List<Map<String,dynamic>>> _memberships;
  late Future<List<Map<String,dynamic>>> _freezes;
  late Future<List<Map<String,dynamic>>> _announcements;
  late Future<Map<String,dynamic>?> _gym;
  final _name=TextEditingController(); final _phone=TextEditingController();
  bool _saving=false;
  String get _uid=>Supabase.instance.client.auth.currentUser!.id;
  @override void initState(){super.initState();_load();}
  @override void dispose(){_name.dispose();_phone.dispose();super.dispose();}
  void _load(){
    final client=Supabase.instance.client;
    _profile=client.from('profiles').select('full_name,phone,role').eq('id',_uid).single().then((row){_name.text=row['full_name']??'';_phone.text=row['phone']??'';return Map<String,dynamic>.from(row);});
    _freezes=client.from('freeze_requests').select('starts_on,ends_on,status,created_at').eq('member_id',_uid).order('created_at',ascending:false).limit(10).then((rows)=>List<Map<String,dynamic>>.from(rows));
    _memberships=client.from('memberships').select('starts_at,ends_at,status,membership_packages(name)').eq('member_id',_uid).order('ends_at',ascending:false).limit(5).then((rows)=>List<Map<String,dynamic>>.from(rows));
    _gym=client.from('gym_settings').select('gym_name,contact_phone').order('created_at').limit(1).maybeSingle().then((row)=>row==null?null:Map<String,dynamic>.from(row));
    _announcements=client.from('announcements').select('title,body,published_at').eq('published',true).order('published_at',ascending:false).limit(10).then((rows)=>List<Map<String,dynamic>>.from(rows));
  }
  Future<void> _callGym(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    try {
      final launched = await launchUrl(uri);
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Telefon araması başlatılamadı.')));
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Telefon araması başlatılamadı.')));
    }
  }
  Future<void> _save() async{
    setState(()=>_saving=true);
    try{await Supabase.instance.client.from('profiles').update({'full_name':_name.text.trim(),'phone':_phone.text.trim()}).eq('id',_uid);if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Profil güncellendi.')));}
    catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Profil güncellenemedi.')));}
    finally{if(mounted)setState(()=>_saving=false);}
  }
  Future<void> _freeze() async{
    DateTime start=DateTime.now().add(const Duration(days:1));DateTime end=start.add(const Duration(days:6));
    final reason=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:const Text('Üyelik dondurma talebi'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        ListTile(title:const Text('Başlangıç'),subtitle:Text('${start.day}.${start.month}.${start.year}'),onTap:()async{final d=await showDatePicker(context:ctx,firstDate:DateTime.now(),lastDate:DateTime.now().add(const Duration(days:365)),initialDate:start);if(d!=null)setDialog(()=>start=d);}),
        ListTile(title:const Text('Bitiş'),subtitle:Text('${end.day}.${end.month}.${end.year}'),onTap:()async{final d=await showDatePicker(context:ctx,firstDate:start,lastDate:DateTime.now().add(const Duration(days:730)),initialDate:end.isBefore(start)?start:end);if(d!=null)setDialog(()=>end=d);}),
        TextField(controller:reason,decoration:const InputDecoration(labelText:'Açıklama (isteğe bağlı)')),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Talep gönder'))],
    )));
    if(ok==true&&end.isBefore(start)){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Bitiş tarihi başlangıçtan önce olamaz.')));}else if(ok==true){try{await Supabase.instance.client.from('freeze_requests').insert({'member_id':_uid,'starts_on':start.toIso8601String().substring(0,10),'ends_on':end.toIso8601String().substring(0,10),'reason':reason.text.trim()});if(mounted){setState(_load);ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Dondurma talebin işletmeye iletildi.')));}}catch(error){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Talep gönderilemedi. Tekrar dene.')));}}
    reason.dispose();
  }
  Future<void> _complaint() async{
    final subject=TextEditingController();final message=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Öneri veya şikâyet'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:subject,decoration:const InputDecoration(labelText:'Konu')),TextField(controller:message,maxLines:4,decoration:const InputDecoration(labelText:'Mesaj'))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Gönder'))]));
    if(ok==true&&subject.text.trim().isNotEmpty&&message.text.trim().isNotEmpty){try{await Supabase.instance.client.from('complaints').insert({'member_id':_uid,'subject':subject.text.trim(),'message':message.text.trim()});if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Mesajın işletmeye iletildi.')));}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Mesaj gönderilemedi.')));}}
    subject.dispose();message.dispose();
  }
  Widget _sectionTitle(String title, String subtitle, IconData icon) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
    child: Row(children: [
      Container(width: 42, height: 42, decoration: BoxDecoration(
        color: AppTheme.accentSoft, borderRadius: BorderRadius.circular(14)),
        child: Icon(icon, color: AppTheme.lime)),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
        const SizedBox(height: 2),
        Text(subtitle, style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
      ])),
    ]),
  );

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 7,
    child: Scaffold(
      appBar: AppBar(
        title: const Row(children: [
          Icon(Icons.bolt, color: AppTheme.lime),
          SizedBox(width: 8),
          Text('HESABIM', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .6)),
        ]),
        actions: [
          const PhoneLinkButton(),
          IconButton(tooltip: 'Yenile', onPressed: () => setState(_load), icon: const Icon(Icons.refresh)),
        ],
        bottom: const TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            Tab(icon: Icon(Icons.person_outline), text: 'Kişisel'),
            Tab(icon: Icon(Icons.card_membership), text: 'Üyelik'),
            Tab(icon: Icon(Icons.fitness_center), text: 'Antrenman'),
            Tab(icon: Icon(Icons.straighten), text: 'Ölçümler'),
            Tab(icon: Icon(Icons.health_and_safety_outlined), text: 'Sağlık'),
            Tab(icon: Icon(Icons.support_agent), text: 'Destek'),
            Tab(icon: Icon(Icons.campaign_outlined), text: 'Duyurular'),
          ],
        ),
      ),
      body: TabBarView(children: [
        _personalTab(),
        _membershipTab(),
        const MemberWorkoutHistoryTab(),
        const MemberMeasurementsTab(),
        const MemberHealthSummaryTab(),
        _supportTab(),
        _announcementsTab(),
      ]),
    ),
  );

  Widget _personalTab() => FutureBuilder<Map<String,dynamic>>(
    future: _profile,
    builder: (context, s) {
      if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
      if (s.hasError) return const Center(child: Text('Profil bilgileri yüklenemedi. Yenile butonunu kullan.'));
      final profile = s.data!;
      return ListView(padding: const EdgeInsets.all(18), children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Color(0xFF263B50), Color(0xFF142236)]),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppTheme.lime.withValues(alpha: .28)),
          ),
          child: Row(children: [
            CircleAvatar(radius: 34, backgroundColor: AppTheme.accentSoft,
              child: const Icon(Icons.person, size: 36, color: AppTheme.lime)),
            const SizedBox(width: 16),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_name.text.isEmpty ? 'H2H FITNESS ÜYESİ' : _name.text,
                maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              const SizedBox(height: 5),
              Text((profile['role'] ?? 'member').toString().toUpperCase(),
                style: const TextStyle(color: AppTheme.lime, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
              const SizedBox(height: 3),
              Text(Supabase.instance.client.auth.currentUser?.email ?? 'E-posta bilgisi yok', style: const TextStyle(color: Colors.white70, fontSize: 11)),
            ])),
          ]),
        ),
        _sectionTitle('Kişisel bilgiler', 'İletişim bilgilerini güncel tut.', Icons.badge_outlined),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
          TextField(controller: _name, textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Ad soyad', prefixIcon: Icon(Icons.person_outline))),
          const SizedBox(height: 12),
          TextField(controller: _phone, keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Telefon', prefixIcon: Icon(Icons.phone_outlined))),
          const SizedBox(height: 14),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving ? const SizedBox(width: 18,height: 18,child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_outlined),
            label: Text(_saving ? 'Kaydediliyor…' : 'Bilgilerimi kaydet'),
          )),
        ]))),
        _sectionTitle('Hesap güvenliği', 'E-posta adresin giriş hesabından alınır ve burada değiştirilemez.', Icons.shield_outlined),
        Card(child: ListTile(
          leading: const Icon(Icons.verified_user_outlined, color: AppTheme.lime),
          title: const Text('Hesap yetkisi'),
          subtitle: const Text('Uygulama erişimin hesabındaki salon rolüne göre belirlenir.'),
          trailing: const Icon(Icons.lock_outline, color: AppTheme.muted),
        )),
      ]);
    },
  );

  Widget _membershipTab() => ListView(padding: const EdgeInsets.all(18), children: [
    _sectionTitle('Üyelik bilgilerim', 'Paketlerini ve üyelik sürecini takip et.', Icons.card_membership),
    FutureBuilder<List<Map<String,dynamic>>>(
      future: _memberships,
      builder: (context, s) {
        if (s.connectionState != ConnectionState.done) return const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()));
        if (s.hasError) return const Text('Üyelik bilgileri yüklenemedi.');
        final rows = s.data ?? [];
        if (rows.isEmpty) return const Card(child: Padding(padding: EdgeInsets.all(18), child: Text('Henüz üyelik kaydı bulunamadı. Paket bilgilerin burada görünecek.', style: TextStyle(color: AppTheme.muted))));
        return Column(children: rows.map((m) {
          final p = m['membership_packages'] as Map? ?? {};
          final status = (m['status'] ?? '').toString();
          final start = DateTime.tryParse(m['starts_at']?.toString() ?? '');
          final end = DateTime.tryParse(m['ends_at']?.toString() ?? '');
          return MembershipClock(builder: (context, now) {
          final label = membershipStatusLabel(status, start, end, now);
          final active = label == 'Aktif';
          return Card(margin: const EdgeInsets.only(bottom: 10), child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.workspace_premium_outlined, color: AppTheme.lime, size: 28),
              const SizedBox(width: 10),
              Expanded(child: Text(p['name'] as String? ?? 'Üyelik paketi', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: active ? AppTheme.success.withValues(alpha:.12) : AppTheme.panelRaised, borderRadius: BorderRadius.circular(20)),
                child: Text(label, style: TextStyle(color: active ? AppTheme.success : AppTheme.muted, fontSize: 11, fontWeight: FontWeight.w800))),
            ]),
            const Divider(height: 22),
            _infoLine(Icons.play_circle_outline, 'Başlangıç', _dateLabel(m['starts_at'])),
            const SizedBox(height: 8),
            _infoLine(Icons.event_available_outlined, 'Bitiş', _dateLabel(m['ends_at'])),
            const SizedBox(height: 8),
            _infoLine(Icons.timelapse, 'Kalan süre', membershipCountdownLabel(status, start, end, now)),
          ])));
          });
        }).toList());
      },
    ),
    _sectionTitle('Salon bilgileri', 'Gerektiğinde salonla doğrudan iletişime geç.', Icons.location_city),
    FutureBuilder<Map<String,dynamic>?>(
      future: _gym,
      builder: (context, s) {
        if (s.connectionState != ConnectionState.done) return const LinearProgressIndicator();
        final gym = s.data;
        final phone = gym?['contact_phone']?.toString().trim() ?? '';
        return Card(child: ListTile(
          leading: const Icon(Icons.fitness_center, color: AppTheme.lime),
          title: Text(gym?['gym_name']?.toString() ?? 'H2H FITNESS'),
          subtitle: Text(phone.isEmpty ? 'Salon telefon numarası eklenmemiş.' : phone),
          trailing: phone.isEmpty ? null : IconButton(onPressed: () => _callGym(phone), icon: const Icon(Icons.call)),
          onTap: phone.isEmpty ? null : () => _callGym(phone),
        ));
      },
    ),
  ]);

  Widget _infoLine(IconData icon, String label, String value) => Row(children: [
    Icon(icon, size: 18, color: AppTheme.muted),
    const SizedBox(width: 9),
    Text('$label: ', style: const TextStyle(color: AppTheme.muted)),
    Expanded(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700))),
  ]);

  String _dateLabel(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return '—';
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  Widget _supportTab() => ListView(padding: const EdgeInsets.all(18), children: [
    _sectionTitle('Üyelik dondurma', 'Tarih aralığını belirleyip salon yönetimine talep gönder.', Icons.pause_circle_outline),
    Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Planların veya seyahatin nedeniyle ara vermen gerekiyorsa talep oluşturabilirsin.', style: TextStyle(color: AppTheme.muted, height: 1.4)),
      const SizedBox(height: 14),
      SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: _freeze, icon: const Icon(Icons.calendar_month), label: const Text('Dondurma talebi oluştur'))),
    ]))),
    const SizedBox(height: 8),
    _sectionTitle('Taleplerimin durumu', 'Gönderdiğin son dondurma talepleri.', Icons.history),
    FutureBuilder<List<Map<String,dynamic>>>(
      future: _freezes,
      builder: (context, s) {
        if (s.connectionState != ConnectionState.done) return const LinearProgressIndicator();
        if (s.hasError) return const Text('Talepler yüklenemedi.');
        final rows = s.data ?? [];
        if (rows.isEmpty) return const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Henüz bir dondurma talebin yok.', style: TextStyle(color: AppTheme.muted))));
        return Column(children: rows.map((r) {
          final status = r['status'] == 'approved' ? 'Onaylandı' : r['status'] == 'rejected' ? 'Reddedildi' : 'İnceleniyor';
          final color = r['status'] == 'approved' ? AppTheme.success : r['status'] == 'rejected' ? AppTheme.danger : AppTheme.warning;
          return Card(child: ListTile(
            leading: Icon(Icons.event_note, color: color),
            title: Text('${r['starts_on']} – ${r['ends_on']}'),
            subtitle: Text(status),
            trailing: Icon(Icons.circle, color: color, size: 10),
          ));
        }).toList());
      },
    ),
    const SizedBox(height: 12),
    _sectionTitle('Bize ulaş', 'Önerini veya yaşadığın sorunu salon yönetimine ilet.', Icons.forum_outlined),
    Card(child: ListTile(
      leading: const Icon(Icons.support_agent, color: AppTheme.lime),
      title: const Text('Öneri veya şikâyet gönder'),
      subtitle: const Text('Mesajın salon yönetimine iletilir.'),
      trailing: const Icon(Icons.chevron_right),
      onTap: _complaint,
    )),
  ]);

  Widget _announcementsTab() => FutureBuilder<List<Map<String,dynamic>>>(
    future: _announcements,
    builder: (context, s) {
      if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
      if (s.hasError) return const Center(child: Text('Duyurular yüklenemedi. Yeniden deneyebilirsin.'));
      final rows = s.data ?? [];
      if (rows.isEmpty) return const Center(child: Padding(padding: EdgeInsets.all(28), child: Text('Şu anda yayınlanmış bir salon duyurusu yok.', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.muted))));
      return ListView(padding: const EdgeInsets.all(18), children: [
        _sectionTitle('Salon duyuruları', 'Salonundan gelen güncel bilgilendirmeler.', Icons.campaign_outlined),
        ...rows.map((a) => Card(margin: const EdgeInsets.only(bottom: 10), child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(a['title']?.toString() ?? 'Duyuru', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          if ((a['published_at'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(_dateLabel(a['published_at']), style: const TextStyle(color: AppTheme.lime, fontSize: 11)),
          ],
          const SizedBox(height: 10),
          Text(a['body']?.toString() ?? '', style: const TextStyle(color: AppTheme.muted, height: 1.4)),
        ])))),
      ]);
    },
  );
}
