import '../staff/staff_application_screen.dart';
import 'member_profile_insights.dart';
import 'member_screen_ui.dart';
import 'membership_countdown.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/widgets/settled_dialog.dart';

class MemberProfileScreen extends StatefulWidget {
  const MemberProfileScreen({super.key});
  @override
  State<MemberProfileScreen> createState() => _MemberProfileScreenState();
}

class _MemberProfileScreenState extends State<MemberProfileScreen> {
  late Future<Map<String, dynamic>> _profile;
  late Future<List<Map<String, dynamic>>> _memberships;
  late Future<List<Map<String, dynamic>>> _freezes;
  late Future<List<Map<String, dynamic>>> _announcements;
  late Future<Map<String, dynamic>?> _gym;
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _saving = false;
  String? _savedName;
  String get _uid => Supabase.instance.client.auth.currentUser!.id;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _load() {
    _savedName = null;
    final client = Supabase.instance.client;
    _profile = client
        .from('profiles')
        .select('full_name,phone,role')
        .eq('id', _uid)
        .single()
        .then((row) {
      if (mounted) {
        _name.text = row['full_name'] ?? '';
        _phone.text = row['phone'] ?? '';
      }
      return Map<String, dynamic>.from(row);
    });
    _freezes = client
        .from('freeze_requests')
        .select('starts_on,ends_on,status,created_at')
        .eq('member_id', _uid)
        .order('created_at', ascending: false)
        .limit(10)
        .then((rows) => List<Map<String, dynamic>>.from(rows));
    _memberships = client
        .from('memberships')
        .select('starts_at,ends_at,status,membership_packages(name)')
        .eq('member_id', _uid)
        .order('ends_at', ascending: false)
        .limit(5)
        .then((rows) => List<Map<String, dynamic>>.from(rows));
    _gym = client
        .from('gym_settings')
        .select('gym_name,contact_phone')
        .order('created_at')
        .limit(1)
        .maybeSingle()
        .then((row) => row == null ? null : Map<String, dynamic>.from(row));
    _announcements = client
        .from('announcements')
        .select('title,body,published_at')
        .eq('published', true)
        .order('published_at', ascending: false)
        .limit(10)
        .then((rows) => List<Map<String, dynamic>>.from(rows));
    // Lower sections may not mount until the member scrolls to them.
    // Keep their failures available to each FutureBuilder without unhandled errors.
    for (final future in [
      _profile,
      _memberships,
      _freezes,
      _gym,
      _announcements
    ]) {
      future.ignore();
    }
  }

  bool _withdrawing=false;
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
  Future<void> _save() async{
    setState(()=>_saving=true);
    try{await Supabase.instance.client.from('profiles').update({'full_name':_name.text.trim(),'phone':_phone.text.trim()}).eq('id',_uid);if(mounted){setState(()=>_savedName=_name.text.trim());ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Profil güncellendi.')));}}
    catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Profil güncellenemedi.')));}
    finally{if(mounted)setState(()=>_saving=false);}
  }
  Future<void> _freeze() async{
    DateTime start=DateTime.now().add(const Duration(days:1));DateTime end=start.add(const Duration(days:6));
    final reason=TextEditingController();
    final ok=await showSettledDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      scrollable:true,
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
  void _refresh() => setState(_load);

  void _open(String title, Widget page) => Navigator.of(context).push<void>(
        MaterialPageRoute(
            builder: (_) => Scaffold(
                  appBar: AppBar(title: Text(title)),
                  body: page,
                )),
      );

  Widget _data<T>(Future<T> future, Widget Function(T) content) =>
      FutureBuilder<T>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const LinearProgressIndicator();
          }
          if (snapshot.hasError) {
            return TextButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
              label: const Text('Bilgiler yüklenemedi. Tekrar dene.'),
            );
          }
          return content(snapshot.data as T);
        },
      );

  Widget _heading(IconData icon, String title, {int? count}) => Row(children: [
        Icon(icon, color: AppTheme.muted, size: 21),
        const SizedBox(width: 8),
        Flexible(
            child: Text(title,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800))),
        if (count != null) ...[
          const SizedBox(width: 8),
          MemberStatusPill('$count', color: AppTheme.muted),
        ],
      ]);

  Widget _action(IconData icon, String title, VoidCallback? onTap,
          {String? subtitle, Color tone = AppTheme.muted}) =>
      ListTile(
        leading: Icon(icon, color: tone),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      );

  Widget _actions(List<Widget> items) => MemberPanel(
        padding: EdgeInsets.zero,
        child: Column(children: [
          for (final (index, item) in items.indexed) ...[
            if (index > 0) const Divider(height: 1, color: AppTheme.line),
            item,
          ],
        ]),
      );

  String _shortDate(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return '—';
    return MaterialLocalizations.of(context).formatCompactDate(date);
  }

  DateTime? _salonTime(Object? value) =>
      DateTime.tryParse(value?.toString() ?? '')
          ?.toUtc()
          .add(const Duration(hours: 3));

  Widget _membershipCard(Map<String, dynamic> membership) {
    final rawEnd = DateTime.tryParse(membership['ends_at']?.toString() ?? '');
    final start = DateTime.tryParse(membership['starts_at']?.toString() ?? '');
    final end = _salonTime(membership['ends_at']);
    final local = MaterialLocalizations.of(context);
    final status = membershipStatusLabel(
      membership['status'] as String?,
      start,
      rawEnd,
      DateTime.now(),
    );
    final active = status == 'Aktif';
    final label = (membership['membership_packages'] as Map?)?['name'];
    return MemberPanel(
      accent: active,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          runSpacing: 8,
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text.rich(TextSpan(children: [
              WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: Icon(Icons.credit_card_outlined,
                          color: AppTheme.lime, size: 20))),
              TextSpan(
                  text: 'H2H MEMBER',
                  style: TextStyle(
                      color: AppTheme.muted, fontWeight: FontWeight.w800)),
            ])),
            MemberStatusPill(active ? '● AKTİF' : status, filled: active),
          ],
        ),
        const SizedBox(height: 12),
        Text(label?.toString() ?? 'Üyelik',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w800)),
        if (end != null)
          Text(
            'Bitiş: ${local.formatMediumDate(end)} · ${local.formatTimeOfDay(TimeOfDay.fromDateTime(end), alwaysUse24HourFormat: true)}',
            style: const TextStyle(color: AppTheme.muted),
          ),
        const Divider(height: 22, color: AppTheme.line),
        const Text('H2H Fitness Üye Kartı',
            style: TextStyle(color: AppTheme.muted)),
      ]),
    );
  }

  Widget _profileForm(Map<String, dynamic> profile) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MemberPanel(
            accent: true,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
            child: Column(children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.lime.withValues(alpha: .10),
                  border: Border.all(color: AppTheme.lime, width: 2),
                  boxShadow: [
                    BoxShadow(
                        color: AppTheme.lime.withValues(alpha: .24),
                        blurRadius: 16)
                  ],
                ),
                child: const Icon(Icons.person_rounded,
                    size: 44, color: AppTheme.lime),
              ),
              const SizedBox(height: 12),
              Text(
                  _savedName ??
                      profile['full_name']?.toString() ??
                      'Üye profili',
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              const MemberStatusPill('H2H FITNESS ÜYESİ', filled: true),
            ]),
          ),
          const SizedBox(height: 18),
          TextField(
            enabled: !_saving,
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
                labelText: 'Ad soyad', prefixIcon: Icon(Icons.person_outline)),
          ),
          const SizedBox(height: 12),
          TextField(
            enabled: !_saving,
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
                labelText: 'Telefon', prefixIcon: Icon(Icons.call_outlined)),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check_circle_outline),
            label: Text(_saving ? 'Kaydediliyor…' : 'Profili kaydet'),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: memberSectionAppBar('PROFİLİM', _refresh),
        body: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          children: [
            _data(_profile, _profileForm),
            const SizedBox(height: 16),
            _actions([
              _action(Icons.info_outline, 'AI veri aktarım izni', _aiPrivacy,
                  subtitle: 'İzin durumunu görüntüle veya geri çek',
                  tone: AppTheme.lime),
              _action(Icons.verified_user_outlined, 'Yaş ve veli doğrulaması',
                  _ageStatus,
                  tone: AppTheme.lime),
              _action(Icons.straighten, 'Ölçüm geçmişi',
                  () => _open('Ölçüm geçmişi', const MemberMeasurementsTab()),
                  tone: AppTheme.lime),
              _action(Icons.health_and_safety_outlined, 'Sağlık özeti',
                  () => _open('Sağlık özeti', const MemberHealthSummaryTab()),
                  tone: AppTheme.lime),
              _action(
                  Icons.delete_outline, 'Hesap silme talebi', _requestDeletion,
                  tone: AppTheme.lime),
            ]),
            const SizedBox(height: 20),
            _data(
                _memberships,
                (rows) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (rows.isEmpty)
                          const MemberPanel(
                              child: Text('Üyelik kaydı bulunamadı.')),
                        for (final membership in rows)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _membershipCard(membership),
                          ),
                      ],
                    )),
            const SizedBox(height: 16),
            _data(
                _freezes,
                (rows) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _heading(
                            Icons.event_busy_outlined, 'Dondurma Taleplerim',
                            count: rows.length),
                        const SizedBox(height: 10),
                        _actions([
                          if (rows.isEmpty)
                            const ListTile(
                                title: Text('Dondurma talebin bulunmuyor.')),
                          for (final request in rows)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 11),
                              child: Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                runSpacing: 5,
                                spacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                      '${_shortDate(request['starts_on'])} – ${_shortDate(request['ends_on'])}'),
                                  switch (request['status']) {
                                    'approved' => const MemberStatusPill(
                                        'Onaylandı',
                                        color: AppTheme.success),
                                    'rejected' => const MemberStatusPill(
                                        'Reddedildi',
                                        color: AppTheme.danger),
                                    _ => const MemberStatusPill('Bekliyor',
                                        color: AppTheme.warning),
                                  },
                                ],
                              ),
                            ),
                        ]),
                      ],
                    )),
            const SizedBox(height: 12),
            _actions([
              _action(Icons.pause_circle_outline,
                  'Üyeliğimi dondurmak istiyorum', _freeze)
            ]),
            const SizedBox(height: 8),
            _actions([
              _action(Icons.support_agent, 'Öneri / şikâyet gönder', _complaint)
            ]),
            const SizedBox(height: 22),
            _heading(Icons.shield_outlined, 'Gizlilik ve Açık Rıza'),
            const SizedBox(height: 10),
            _actions([
              _action(
                  Icons.info_outline,
                  _withdrawing ? 'İşleniyor…' : 'Sağlık verisi rızamı geri çek',
                  _withdrawing ? null : _withdrawHealthConsent),
              _action(Icons.delete_outline, 'Sağlık kayıtlarımı sil',
                  _withdrawing ? null : _eraseHealthData),
            ]),
            const SizedBox(height: 22),
            _heading(Icons.campaign_outlined, 'Duyurular'),
            const SizedBox(height: 10),
            _data(
                _announcements,
                (rows) => _actions([
                      if (rows.isEmpty)
                        const ListTile(title: Text('Henüz duyuru yok.')),
                      for (final announcement in rows)
                        ListTile(
                          leading:
                              const Icon(Icons.campaign, color: AppTheme.lime),
                          title: Text(announcement['title'] as String),
                          subtitle: Text([
                            announcement['body'] as String,
                            if (_salonTime(announcement['published_at'])
                                case final date?)
                              MaterialLocalizations.of(context)
                                  .formatMediumDate(date),
                          ].join('\n')),
                        ),
                    ])),
            const SizedBox(height: 22),
            _heading(Icons.location_city_outlined, 'Salon iletişim bilgileri'),
            const SizedBox(height: 10),
            _data(_gym, (gym) {
              final phone = gym?['contact_phone']?.toString().trim() ?? '';
              return _actions([
                _action(
                    Icons.call_outlined,
                    gym?['gym_name']?.toString() ?? 'Spor salonu',
                    phone.isEmpty ? null : () => _callGym(phone),
                    subtitle: phone.isEmpty
                        ? 'Salon telefon numarası henüz eklenmedi.'
                        : phone),
              ]);
            }),
            const SizedBox(height: 8),
            _actions([
              _action(
                  Icons.person_add_alt,
                  'Personel başvurusu',
                  () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => const StaffApplicationScreen(),
                      ))),
            ]),
          ],
        ),
      );
}
