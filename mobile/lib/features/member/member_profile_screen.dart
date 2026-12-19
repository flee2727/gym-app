import '../../core/notifications/push_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/profile_avatar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'member_profile_insights.dart';
import 'membership_summary_card.dart';
import 'member_profile_header.dart';
import 'member_notifications_screen.dart';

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
  bool _saving=false, _editing=false, _choosingPhoto=false;
  Uint8List? _photo;
  bool _photoShared=false;
  bool _photoReady=false;
  ProfilePhotoStore get _photoStore=>ProfilePhotoStore(Supabase.instance.client);
  bool get _photoSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  Future<void> _loadPhoto() async {
    final account=_uid;
    try {
      final photo=await _photoStore.read(account);
      final shared=await _photoStore.shared();
      if(mounted&&Supabase.instance.client.auth.currentUser?.id==account) setState((){_photo=photo;_photoShared=shared;_photoReady=true;});
    }catch(_){if(mounted)setState(()=>_photoReady=false);}
  }
  Future<void> _choosePhoto() async {
    if(_choosingPhoto||!_photoSupported)return;
    final account=_uid;
    final accepted=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Profil fotoğrafı'),
      content:const Text('Fotoğraf hesabına yüklenir ve diğer cihazlarında görünür. Yetkili personelle paylaşmak tamamen isteğe bağlıdır.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Fotoğraf seç'))],
    ));
    if(accepted!=true||!mounted)return;
    setState(()=>_choosingPhoto=true);
    try{
      final bytes=await const MethodChannel('h2hfitness/profile_photo').invokeMethod<Uint8List>('pickPhoto');
      if(!mounted||Supabase.instance.client.auth.currentUser?.id!=account||bytes==null)return;
      await _photoStore.upload(bytes);
      if(mounted&&Supabase.instance.client.auth.currentUser?.id==account) await _loadPhoto();
    }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Fotoğraf yüklenemedi. Tekrar dene.')));}
    finally{if(mounted)setState(()=>_choosingPhoto=false);}
  }
  Future<void> _setPhotoShared(bool enabled) async {
    setState(()=>_choosingPhoto=true);
    try{await _photoStore.setShared(enabled);if(mounted)setState(()=>_photoShared=enabled);}
    catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Görünürlük güncellenemedi.')));}
    finally{if(mounted)setState(()=>_choosingPhoto=false);}
  }
  Future<void> _removePhoto() async {
    setState(()=>_choosingPhoto=true);
    try{await _photoStore.remove();if(mounted)setState((){_photo=null;_photoShared=false;});}
    catch(_){if(mounted){await _loadPhoto();if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Fotoğraf kaldırılamadı.')));}}
    finally{if(mounted)setState(()=>_choosingPhoto=false);}
  }

  String get _uid=>Supabase.instance.client.auth.currentUser!.id;
  @override void initState(){super.initState();_load();_loadPhoto();}
  final _pageRevision = ValueNotifier<int>(0);
  @override void dispose(){_pageRevision.dispose();_name.dispose();_phone.dispose();super.dispose();}
  void _load(){
    final client=Supabase.instance.client;
    _profile=client.from('profiles').select('full_name,phone,role').eq('id',_uid).single().then((row){if(mounted){_name.text=row['full_name']??'';_phone.text=row['phone']??'';}return Map<String,dynamic>.from(row);});
    _freezes=client.from('freeze_requests').select('starts_on,ends_on,status,created_at').eq('member_id',_uid).order('created_at',ascending:false).limit(10).then((rows)=>List<Map<String,dynamic>>.from(rows));
    _memberships=client.from('memberships').select('starts_at,ends_at,status,membership_packages(name)').eq('member_id',_uid).order('ends_at',ascending:false).limit(5).then((rows)=>List<Map<String,dynamic>>.from(rows));
    _gym=client.from('gym_settings').select('gym_name,contact_phone').order('created_at').limit(1).maybeSingle().then((row)=>row==null?null:Map<String,dynamic>.from(row));
    _announcements=client.from('announcements').select('title,body,published_at').eq('published',true).order('published_at',ascending:false).limit(10).then((rows)=>List<Map<String,dynamic>>.from(rows));
    for (final future in <Future<dynamic>>[_profile,_freezes,_memberships,_gym,_announcements]) {
      future.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    }
    _pageRevision.value++;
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
    try{await Supabase.instance.client.from('profiles').update({'full_name':_name.text.trim(),'phone':_phone.text.trim()}).eq('id',_uid);if(mounted){setState((){_editing=false;_load();});ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Profil güncellendi.')));}}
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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Hesabım'), actions: [
      IconButton(tooltip: 'Yenile', onPressed: () {setState(_load);_loadPhoto();}, icon: const Icon(Icons.refresh)),
    ]),
    body: _personalTab(),
  );

  void _openProfilePage(BuildContext context, String title, Widget Function() body) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => Scaffold(
      appBar: AppBar(title: Text(title)), body: ValueListenableBuilder<int>(
        valueListenable: _pageRevision, builder: (_, __, ___) => body(),
      ),
    )));
  }

  Widget _personalTab() => FutureBuilder<Map<String,dynamic>>(
    future: _profile,
    builder: (context, s) {
      if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
      if (s.hasError) return const Center(child: Text('Profil bilgileri yüklenemedi. Yenile butonunu kullan.'));
      return ListView(padding: const EdgeInsets.all(18), children: [
        MemberProfileHeader(
          name: s.data?['full_name']?.toString() ?? '',
          email: Supabase.instance.client.auth.currentUser?.email,
          photo: _photo,
          onEdit: () => setState(() => _editing = !_editing),
          onPhoto: _photoSupported && !_choosingPhoto ? _choosePhoto : null,
          onRemovePhoto: _choosingPhoto ? null : _removePhoto,
        ),
        if (_photoReady && _photo != null) SwitchListTile(
          title:const Text('Yetkili personelle paylaş'),
          subtitle:const Text('Yönetici, resepsiyon ve sana atanmış uzmanlarla.'),
          value:_photoShared,onChanged:_choosingPhoto?null:_setPhotoShared),
        if (!_photoReady) TextButton(onPressed:_loadPhoto,child:const Text('Fotoğrafı yeniden yükle')),

        const SizedBox(height: 16),
        FutureBuilder<List<Map<String,dynamic>>>(
          future: _memberships,
          builder: (context, membership) {
            if (membership.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            if (membership.hasError) {
              return const Card(child: ListTile(title: Text('Üyelik bilgileri yüklenemedi.')));
            }
            final rows = membership.data ?? [];
            if (rows.isEmpty) {
              return const Card(child: ListTile(title: Text('Henüz üyelik kaydı yok.')));
            }
            final m = rows.first;
            final package = m['membership_packages'] as Map? ?? {};
            return MembershipSummaryCard(
              title: package['name']?.toString() ?? 'Üyelik paketi',
              status: (m['status'] ?? '').toString(),
              start: DateTime.tryParse(m['starts_at']?.toString() ?? ''),
              end: DateTime.tryParse(m['ends_at']?.toString() ?? ''),
              onOpen: () => _openProfilePage(context, 'Üyelik', _membershipTab),
            );
          },
        ),
        if (_editing) ...[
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
        ],
        const SizedBox(height: 16),
        const Text('Hesabım', style: TextStyle(color: AppTheme.muted, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Card(child: Column(children: [
          _profileMenu(context, Icons.history, 'Antrenman geçmişi', () => const MemberWorkoutHistoryTab()),
          _profileMenu(context, Icons.health_and_safety_outlined, 'Sağlık bilgileri', () => const MemberHealthSummaryTab()),
          _profileMenu(context, Icons.straighten, 'Ölçümler', () => const MemberMeasurementsTab()),
          _profileMenu(context, Icons.campaign_outlined, 'Duyurular', _announcementsTab),
          ListTile(leading: const Icon(Icons.notifications_none), title: const Text('Bildirimler'), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationInboxScreen()))),
          _profileMenu(context, Icons.support_agent, 'Destek', _supportTab),
        ])),
        const SizedBox(height: 12),
        Card(child: ListTile(
          leading: const Icon(Icons.logout, color: AppTheme.danger),
          title: const Text('Çıkış yap', style: TextStyle(color: AppTheme.danger)),
          onTap: () async {
            final accepted = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
              title: const Text('Oturum kapatılsın mı?'),
              actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
                FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Çıkış yap'))],
            ));
            if (accepted == true && mounted) await signOutWithPush(Supabase.instance.client);
          },
        )),
      ]);
    },
  );

  Widget _profileMenu(BuildContext context, IconData icon, String label, Widget Function() page) =>
    ListTile(leading: Icon(icon), title: Text(label), trailing: const Icon(Icons.chevron_right),
      onTap: () => _openProfilePage(context, label, page));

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
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: MembershipSummaryCard(title: p['name']?.toString() ?? 'Üyelik paketi', status: status, start: start, end: end),
          );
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
