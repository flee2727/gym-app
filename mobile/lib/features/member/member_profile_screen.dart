import '../staff/staff_application_screen.dart';
import 'member_profile_insights.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/legal_links.dart';
import '../../core/widgets/settled_dialog.dart';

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
  bool _withdrawing=false, _deletingAccount=false;
  Future<void> _deleteAccountPermanently() async {
    final confirmed=await showSettledDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Hesabımı kalıcı olarak sil'),
      content:const Text('Hesabın, oturumların ve sana bağlı üyelik, yoklama, sağlık/ölçüm, antrenman, beslenme, bildirim ve topluluk verileri silinir. Bu işlem geri alınamaz. Devam etmek istiyor musun?'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Kalıcı olarak sil'))],
    ));
    if(confirmed!=true||!mounted)return;
    setState(()=>_deletingAccount=true);
    final client=Supabase.instance.client;
    try {
      try {
        await client.rpc('delete_my_member_account');
      } on PostgrestException catch (error) {
        // The RPC ships with a forward-only migration; until it is applied,
        // keep the reviewed request path available instead of failing the user.
        if (error.code != 'PGRST202' && !error.message.contains('delete_my_member_account')) rethrow;
        await client.rpc('request_my_account_deletion');
        if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Hesap silme talebin incelemeye alındı. İşletme en kısa sürede dönüş yapacak.')));
        return;
      }
      try { await client.auth.signOut(); } catch (_) {}
    } catch (_) {
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Hesap silinemedi. Destek ekibine başvur.')));
    } finally {if(mounted)setState(()=>_deletingAccount=false);}
  }
  Future<void> _withdrawHealthConsent() async {
    final confirmed=await showSettledDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Sağlık verisi açık rızasını geri çek'),
      content:const Text('Sağlık beyanındaki hassas cevaplar kaldırılır ve personelin bu beyana erişimi durdurulur. Üyeliğin devam eder.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Rızamı geri çek'))],
    ));
    if(confirmed!=true||!mounted)return;
    setState(()=>_withdrawing=true);
    try {
      await Supabase.instance.client.rpc('withdraw_health_consent');
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sağlık verisi rızan geri çekildi.')));
    } catch (_) {
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('İşlem tamamlanamadı. Tekrar deneyin.')));
    } finally {if(mounted)setState(()=>_withdrawing=false);}
  }
  Future<void> _eraseHealthData() async {
    final ok=await showSettledDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Sağlık kayıtlarımı sil'),
      content:const Text('Sağlık rızan geri çekilir; ölçümler, öğünler, AI öğün analizleri, su kayıtları ve beslenme programları canlı sistemden silinir. Bu işlem geri alınamaz. Üyeliğin korunur.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Rızamı geri çek ve sil'))],
    ));
    if(ok!=true||!mounted)return;
    setState(()=>_withdrawing=true);
    try {
      await Supabase.instance.client.rpc('erase_my_optional_health_data');
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Canlı sistemdeki ilgili sağlık kayıtları silindi.')));
    } catch (_) {
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Silme işlemi tamamlanamadı.')));
    } finally {if(mounted)setState(()=>_withdrawing=false);}
  }
  Future<void> _aiPrivacy() async {
    final client=Supabase.instance.client;
    try {
      final row=await client.from('ai_transfer_permissions').select('accepted').eq('user_id',_uid).eq('notice_version','v1').maybeSingle();
      if(!mounted)return;
      final accepted=row?['accepted']==true;
      final toggle=await showSettledDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
        title:const Text('AI veri aktarım izni'),
        content:SingleChildScrollView(child:Text('Durum: ${accepted?'İzin kayıtlı':'İzin yok'}. İsteğe bağlı yapay zekâ özelliklerini (spor asistanı, öğün analizi) kullandığınızda yalnızca ilgili veriler yurt dışındaki yapay zekâ sağlayıcısına (Groq) aktarılabilir; sağlık formu ve iletişim bilgileri gönderilmez. İzin vermemeniz üyeliğinizi etkilemez ve izninizi istediğiniz zaman geri çekebilirsiniz.')),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Kapat')),
          if(accepted)
            TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('İzni geri çek'))
          else
            FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('İzin ver')),
        ],
      ));
      if(toggle!=true||!mounted)return;
      final nextAccepted=!accepted;
      await client.rpc('set_ai_transfer_permission',params:{'p_accepted':nextAccepted,'p_version':'v1'});
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(nextAccepted?'AI aktarım izni açıldı.':'AI aktarım izni kapalı.')));
    } catch (_) {if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('İzin durumu güncellenemedi.')));}
  }
  Future<void> _requestDeletion() async {
    final ok=await showSettledDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Hesap silme talebi'),content:const Text('Talebin incelemeye alınır. Bu işlem hesabını hemen silmez. Yasal saklama yükümlülükleri değerlendirilir.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Talep oluştur'))]));
    if(ok!=true||!mounted)return;
    try {await Supabase.instance.client.rpc('request_my_account_deletion');if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Hesap silme talebin kaydedildi.')));}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Talep kaydedilemedi.')));}
  }
  Future<void> _ageStatus() async {
    try {
      final status=await Supabase.instance.client.rpc('my_age_review_status');
      if(!mounted)return;
      final message=status=='adult_review_recorded'?'Yetişkin yaş incelemesi kayıtlı.':status=='guardian_review_recorded'?'Yaş ve veli incelemesi kayıtlı.':'Doğrulama bekleniyor. Salon yetkilisine başvur.';
      await showSettledDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Yaş ve veli doğrulaması'),content:Text(message),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Kapat'))]));
    }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Doğrulama durumu alınamadı.')));}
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
  Future<void> _openUrl(String url, String label) async {
    try {
      final launched = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$label açılamadı.')));
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$label açılamadı.')));
    }
  }
  Future<void> _contactSupport() => _openUrl(
        Uri(scheme: 'mailto', path: supportEmail, queryParameters: {'subject': 'H2HFITNESS destek'}).toString(),
        'Destek e-postası',
      );
  Future<void> _save() async{
    setState(()=>_saving=true);
    try{await Supabase.instance.client.from('profiles').update({'full_name':_name.text.trim(),'phone':_phone.text.trim()}).eq('id',_uid);if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Profil güncellendi.')));}
    catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Profil güncellenemedi.')));}
    finally{if(mounted)setState(()=>_saving=false);}
  }
  Future<void> _freeze() async{
    DateTime start=DateTime.now().add(const Duration(days:1));DateTime end=start.add(const Duration(days:6));
    final reason=TextEditingController();
    final ok=await showSettledDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:const Text('Üyelik dondurma talebi'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        ListTile(title:const Text('Başlangıç'),subtitle:Text('${start.day}.${start.month}.${start.year}'),onTap:()async{final d=await showDatePicker(context:ctx,firstDate:DateTime.now(),lastDate:DateTime.now().add(const Duration(days:365)),initialDate:start);if(d!=null)setDialog(()=>start=d);}),
        ListTile(title:const Text('Bitiş'),subtitle:Text('${end.day}.${end.month}.${end.year}'),onTap:()async{final d=await showDatePicker(context:ctx,firstDate:start,lastDate:DateTime.now().add(const Duration(days:730)),initialDate:end.isBefore(start)?start:end);if(d!=null)setDialog(()=>end=d);}),
        TextField(controller:reason,decoration:const InputDecoration(labelText:'Açıklama (isteğe bağlı)')),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Talep gönder'))],
    )));
    if(ok==true&&end.isBefore(start)){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Bitiş tarihi başlangıçtan önce olamaz.')));}else if(ok==true){try{await Supabase.instance.client.from('freeze_requests').insert({'member_id':_uid,'starts_on':start.toIso8601String().substring(0,10),'ends_on':end.toIso8601String().substring(0,10),'reason':reason.text.trim()});if(mounted){setState(_load);ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Dondurma talebin işletmeye iletildi.')));}}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Talep gönderilemedi.')));}}
    reason.dispose();
  }
  Future<void> _complaint() async{
    final subject=TextEditingController();final message=TextEditingController();
    final ok=await showSettledDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Öneri veya şikâyet'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:subject,decoration:const InputDecoration(labelText:'Konu')),TextField(controller:message,maxLines:4,decoration:const InputDecoration(labelText:'Mesaj'))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Gönder'))]));
    if(ok==true&&subject.text.trim().isNotEmpty&&message.text.trim().isNotEmpty){try{await Supabase.instance.client.from('complaints').insert({'member_id':_uid,'subject':subject.text.trim(),'message':message.text.trim()});if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Mesajın işletmeye iletildi.')));}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Mesaj gönderilemedi.')));}}
    subject.dispose();message.dispose();
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Row(children:[Icon(Icons.bolt,color:AppTheme.lime),SizedBox(width:8),Text('PROFİLİM',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:.6))]),actions:[IconButton(onPressed:()=>setState(_load),icon:const Icon(Icons.refresh))]),body:ListView(padding:const EdgeInsets.all(16),children:[
    FutureBuilder<Map<String,dynamic>>(future:_profile,builder:(c,s)=>s.connectionState!=ConnectionState.done?const LinearProgressIndicator():Column(children:[
      Container(width:double.infinity,padding:const EdgeInsets.all(20),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF263B50),Color(0xFF142236)]),borderRadius:BorderRadius.circular(22),border:Border.all(color:AppTheme.lime.withValues(alpha:.25))),child:Column(children:[CircleAvatar(radius:36,backgroundColor:AppTheme.lime.withValues(alpha:.14),child:const Icon(Icons.person,size:38,color:AppTheme.lime)),const SizedBox(height:12),Text(_name.text.isEmpty?'Üye profili':_name.text,style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),const SizedBox(height:4),const Text('H2H FITNESS ÜYESİ',style:TextStyle(color:AppTheme.lime,fontSize:11,fontWeight:FontWeight.w800,letterSpacing:1.4))])),const SizedBox(height:16),
      TextField(controller:_name,decoration:const InputDecoration(labelText:'Ad soyad')),
      const SizedBox(height:8),TextField(controller:_phone,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'Telefon')),
      const SizedBox(height:10),FilledButton(onPressed:_saving?null:_save,child:Text(_saving?'Kaydediliyor...':'Profili kaydet')),
    ])),
    ListTile(leading:const Icon(Icons.privacy_tip_outlined),title:const Text('AI veri aktarım izni'),subtitle:const Text('İzin durumunu görüntüle veya geri çek'),onTap:_aiPrivacy),
    ListTile(leading:const Icon(Icons.verified_user_outlined),title:const Text('Yaş ve veli doğrulaması'),onTap:_ageStatus),
    ListTile(leading:const Icon(Icons.delete_outline),title:const Text('Hesap silme talebi (inceleme)'),subtitle:const Text('Hemen silmek istemiyorsan işletmeye ilet'),onTap:_requestDeletion),
    for (final (title, icon, screen) in const [
      ('Ölçüm geçmişi', Icons.monitor_weight_outlined, MemberMeasurementsTab()),
      ('Sağlık özeti', Icons.health_and_safety_outlined, MemberHealthSummaryTab()),
    ])
      ListTile(
        leading: Icon(icon),
        title: Text(title),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => Scaffold(appBar: AppBar(title: Text(title)), body: screen),
        )),
      ),
    ListTile(
      leading: const Icon(Icons.person_add_alt),
      title: const Text('Personel başvurusu'),
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => const StaffApplicationScreen(),
      )),
    ),
    const Divider(height:32),Text('Salon iletişim bilgileri',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
    FutureBuilder<Map<String,dynamic>?>(future:_gym,builder:(c,s){
      if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();
      final gym=s.data;
      final phone=gym?['contact_phone']?.toString().trim()??'';
      return Card(child:ListTile(
        leading:const Icon(Icons.location_city),
        title:Text(gym?['gym_name']?.toString()??'Spor salonu'),
        subtitle:Text(phone.isEmpty?'Salon telefon numarası henüz eklenmedi.':phone),
        trailing:phone.isEmpty?null:IconButton(tooltip:'Salonu ara',onPressed:()=>_callGym(phone),icon:const Icon(Icons.call)),
        onTap:phone.isEmpty?null:()=>_callGym(phone),
      ));
    }),
    const Divider(height:32),Text('Üyeliklerim',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
    FutureBuilder<List<Map<String,dynamic>>>(future:_memberships,builder:(c,s){if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();final rows=s.data??[];if(rows.isEmpty)return const ListTile(title:Text('Üyelik kaydı bulunamadı.'));return Column(children:rows.map((m){final p=m['membership_packages'] as Map? ?? {};return ListTile(leading:const Icon(Icons.card_membership),title:Text(p['name'] as String? ?? 'Üyelik'),subtitle:Text('Bitiş: ${m['ends_at']} • ${m['status']}'));}).toList());}),
    const Divider(height:32),Text('Dondurma taleplerim',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
    FutureBuilder<List<Map<String,dynamic>>>(future:_freezes,builder:(c,s){
      if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();
      final rows=s.data??[];
      if(rows.isEmpty)return const ListTile(title:Text('Dondurma talebin bulunmuyor.'));
      return Column(children:rows.map((r){
        final status=r['status']=='approved'?'Onaylandı':r['status']=='rejected'?'Reddedildi':'Bekliyor';
        return ListTile(
          leading:Icon(r['status']=='approved'?Icons.check_circle_outline:r['status']=='rejected'?Icons.cancel_outlined:Icons.hourglass_empty),
          title:Text('${r['starts_on']} – ${r['ends_on']}'),
          subtitle:Text(status),
        );
      }).toList());
    }),
    OutlinedButton.icon(onPressed:_freeze,icon:const Icon(Icons.pause_circle_outline),label:const Text('Üyeliğimi dondurmak istiyorum')),
    OutlinedButton.icon(onPressed:_complaint,icon:const Icon(Icons.support_agent),label:const Text('Öneri / şikâyet gönder')),
    const Divider(height:32),const Text('Gizlilik ve açık rıza'),
    ListTile(leading:const Icon(Icons.policy_outlined),title:const Text('Gizlilik politikası'),subtitle:const Text('Açık web sayfasında görüntüle'),onTap:()=>_openUrl(privacyPolicyUrl,'Gizlilik politikası')),
    ListTile(leading:const Icon(Icons.description_outlined),title:const Text('Kullanım koşulları'),subtitle:const Text('Üyelik ve hizmet koşulları'),onTap:()=>_openUrl(termsOfServiceUrl,'Kullanım koşulları')),
    ListTile(leading:const Icon(Icons.delete_forever_outlined),title:const Text('Hesap silme hakkı'),subtitle:const Text('Uygulama içi ve web silme kanalları'),onTap:()=>_openUrl(accountDeletionUrl,'Hesap silme sayfası')),
    ListTile(leading:const Icon(Icons.support_agent_outlined),title:const Text('Destek ve geri bildirim'),subtitle:Text(supportEmail),onTap:_contactSupport),
    OutlinedButton.icon(onPressed:_withdrawing?null:_withdrawHealthConsent,icon:const Icon(Icons.privacy_tip_outlined),label:Text(_withdrawing?'İşleniyor…':'Sağlık verisi rızamı geri çek')),
    OutlinedButton.icon(onPressed:_withdrawing?null:_eraseHealthData,icon:const Icon(Icons.delete_outline),label:const Text('Sağlık kayıtlarımı sil')),
    OutlinedButton.icon(
      onPressed:_deletingAccount?null:_deleteAccountPermanently,
      icon:_deletingAccount?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.delete_forever_outlined),
      label:Text(_deletingAccount?'Hesap siliniyor…':'Hesabımı kalıcı olarak sil'),
      style:OutlinedButton.styleFrom(foregroundColor:Theme.of(context).colorScheme.error),
    ),
    const Divider(height:32),Text('Duyurular',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
    FutureBuilder<List<Map<String,dynamic>>>(future:_announcements,builder:(c,s){if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();final rows=s.data??[];if(rows.isEmpty)return const ListTile(title:Text('Henüz duyuru yok.'));return Column(children:rows.map((a)=>Card(child:ListTile(leading:const Icon(Icons.campaign),title:Text(a['title'] as String),subtitle:Text(a['body'] as String)))).toList());}),
  ]));
}
