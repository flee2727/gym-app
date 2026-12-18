import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../auth/auth_providers.dart';
import 'member_dashboard_provider.dart';
import 'member_notifications_screen.dart';
import 'member_sport_features_screen.dart';
import 'member_workout_screen.dart';
import '../staff/weekly_service_plan_screen.dart';
import 'member_exercise_log_screen.dart';
import 'member_nutrition_screen.dart';
import 'pt_messaging_screen.dart';

class MemberHomeScreen extends ConsumerWidget {
  const MemberHomeScreen({super.key});

  Future<bool> _canUseSportsAi() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return false;
    final assignment = await client.from('pt_assignments')
        .select('id')
        .eq('member_id', uid)
        .eq('staff_role', 'pt')
        .eq('active', true)
        .lte('starts_on', DateTime.now().toIso8601String().substring(0, 10))
        .or('ends_on.is.null,ends_on.gte.${DateTime.now().toIso8601String().substring(0, 10)}')
        .limit(1);
    if (assignment.isEmpty) return false;
    final now = DateTime.now().toUtc().toIso8601String();
    final memberships = await client.from('memberships')
        .select('id')
        .eq('member_id', uid)
        .eq('status', 'active')
        .lte('starts_at', now)
        .gt('ends_at', now)
        .limit(1);
    return memberships.isNotEmpty;
  }

  @override
  Widget build(BuildContext context,WidgetRef ref){
    final dashboard=ref.watch(memberDashboardProvider);
    return Scaffold(
      appBar:AppBar(title:const Text('H2H FITNESS',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:1)),actions:[
        IconButton(tooltip:'Bildirimler',onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const NotificationInboxScreen())),icon:const Icon(Icons.notifications_outlined)),
        IconButton(tooltip:'PT ile mesajlaşma',onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const PtMessagingScreen())),icon:const Icon(Icons.chat_bubble_outline)),
        IconButton(tooltip:'Yenile',onPressed:()=>ref.invalidate(memberDashboardProvider),icon:const Icon(Icons.refresh)),
        IconButton(tooltip:'Çıkış yap',onPressed:()=>ref.read(authRepositoryProvider).signOut(),icon:const Icon(Icons.logout)),
      ]),
      body:dashboard.when(
        loading:()=>const Center(child:CircularProgressIndicator()),
        error:(e,_)=>Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Text('Ana sayfa yüklenemedi.'),TextButton(onPressed:()=>ref.invalidate(memberDashboardProvider),child:const Text('Tekrar dene'))])),
        data:(data)=>RefreshIndicator(onRefresh:()async=>ref.invalidate(memberDashboardProvider),child:ListView(padding:const EdgeInsets.fromLTRB(20,12,20,34),children:[
          Text('MERHABA',style:Theme.of(context).textTheme.labelLarge?.copyWith(color:AppTheme.lime,letterSpacing:2,fontWeight:FontWeight.w900)),
          const SizedBox(height:4),Text(data.name,style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w900)),
          const SizedBox(height:5),const Text('Bugün kendin için iyi hissettiren bir adım seç.',style:TextStyle(color:AppTheme.muted)),
          const SizedBox(height:16),
          const SizedBox(height:22),
          Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(gradient:const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[AppTheme.panelRaised,AppTheme.navy]),borderRadius:BorderRadius.circular(25),border:Border.all(color:AppTheme.lime.withValues(alpha:.3))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Row(children:[const Icon(Icons.workspace_premium_outlined,color:AppTheme.lime),const SizedBox(width:8),const Expanded(child:Text('ÜYELİK DURUMU',style:TextStyle(color:AppTheme.lime,fontWeight:FontWeight.w900,fontSize:11,letterSpacing:1.3))),Text(data.remainingDays==null?'Kayıt yok':'Aktif',style:const TextStyle(color:Colors.white70,fontSize:11))]),
            const SizedBox(height:12),Text(data.remainingDays==null?'Üyelik bilgini burada takip et':'${data.remainingDays} gün',style:const TextStyle(fontSize:28,fontWeight:FontWeight.w900)),
            Text(data.remainingDays==null?'Üyelik kaydı eklendiğinde otomatik görünür.':'üyeliğinin bitmesine kalan süre',style:const TextStyle(color:Colors.white70,fontSize:12)),
            const SizedBox(height:14),Row(children:[
              Expanded(child:OutlinedButton.icon(onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const DigitalMembershipCardScreen())),icon:const Icon(Icons.badge_outlined),label:const Text('Üyelik kartım'))),
              const SizedBox(width:10),const Expanded(child:_MemberAttendanceAction()),
            ]),
          ])),
          const SizedBox(height:16),
          _ExploreRow(icon:Icons.calendar_view_week,title:'Haftalık programım',subtitle:'Atanan salon randevuları ve görüşmeler',onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const WeeklyServicePlanScreen()))),
          const SizedBox(height:24),const Text('KEŞFET',style:TextStyle(color:AppTheme.lime,fontSize:11,fontWeight:FontWeight.w900,letterSpacing:1.5)),
          _ExploreRow(icon:Icons.accessibility_new_rounded,title:'Hareket kütüphanesi',subtitle:'Hangi hareket hangi kas grubunu çalıştırır?',onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const MovementLibraryScreen()))),
          _ExploreRow(icon:Icons.lightbulb_outline_rounded,title:'Günün önerisi',subtitle:'Kısa, uygulanabilir egzersiz ve dinlenme ipuçları.',onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const DailyTipsScreen()))),
          FutureBuilder<bool>(
            future: _canUseSportsAi(),
            builder: (context, snapshot) => snapshot.data == true
                ? _ExploreRow(icon: Icons.auto_awesome, title: 'AI spor asistanı', subtitle: 'PT programına göre genel antrenman desteği.', onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SportsAssistantScreen())))
                : const SizedBox.shrink(),
          ),
          const SizedBox(height:20),const Text('BUGÜNÜN AKIŞI',style:TextStyle(color:AppTheme.lime,fontSize:11,fontWeight:FontWeight.w900,letterSpacing:1.5)),
          const SizedBox(height:10),const _DailyInsight(),
          const SizedBox(height:22),const Text('ÜYE ALANIN',style:TextStyle(color:AppTheme.lime,fontSize:11,fontWeight:FontWeight.w900,letterSpacing:1.5)),
          const SizedBox(height:8),Wrap(spacing:8,runSpacing:8,children:[
            ActionChip(avatar:const Icon(Icons.fitness_center,size:17),label:const Text('Antrenmanım'),onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const MemberWorkoutScreen()))),
            ActionChip(avatar:const Icon(Icons.playlist_add,size:17),label:const Text('Hareket kaydet'),onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const MemberExerciseLogScreen()))),
            ActionChip(avatar:const Icon(Icons.insights_outlined,size:17),label:const Text('Aktivite'),onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const DailyActivityScreen()))),
            ActionChip(avatar:const Icon(Icons.flag_outlined,size:17),label:const Text('Hedefler'),onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const MemberGrowthHubScreen()))),
            ActionChip(avatar:const Icon(Icons.restaurant_outlined,size:17),label:const Text('Beslenme'),onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const MemberNutritionScreen()))),
          ]),
          const SizedBox(height:20),
          const HomeUpdates(),
          Visibility(
            visible: data.occupancyPercent != null,
            child: Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text('Salon doluluğu %${data.occupancyPercent}', style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
            ),
          ),
          Visibility(
            visible: data.error != null,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(data.error ?? '', style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
            ),
          ),
        ])),
      ),
    );
  }

}

class _MemberAttendanceAction extends StatefulWidget {
  const _MemberAttendanceAction();

  @override
  State<_MemberAttendanceAction> createState() => _MemberAttendanceActionState();
}

class _MemberAttendanceActionState extends State<_MemberAttendanceAction> {
  late Future<Map<String, dynamic>?> _openCheckin;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _openCheckin = _loadOpenCheckin();
  }

  Future<Map<String, dynamic>?> _loadOpenCheckin() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return null;
    return client
        .from('checkins')
        .select('id,checked_in_at')
        .eq('member_id', uid)
        .isFilter('checked_out_at', null)
        .order('checked_in_at', ascending: false)
        .limit(1)
        .maybeSingle();
  }

  Future<void> _toggleAttendance(bool isInside) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final client = Supabase.instance.client;
      if (isInside) {
        await client.rpc('member_checkout');
      } else {
        await client.rpc('member_checkin');
      }
      final refreshed = _loadOpenCheckin();
      if (!mounted) return;
      setState(() => _openCheckin = refreshed);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(isInside
            ? 'Salondan ayrılışın kaydedildi.'
            : 'Salona girişin kaydedildi. İyi antrenmanlar!'),
      ));
    } catch (error) {
      if (!mounted) return;
      final message = error.toString().contains('No valid active membership')
          ? 'Geçerli aktif üyeliğin bulunamadı. Resepsiyonla görüş.'
          : 'İşlem kaydedilemedi. Bağlantını ve üyelik durumunu kontrol et.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _openCheckin,
      builder: (context, snapshot) {
        final isInside = snapshot.data != null;
        final loading = snapshot.connectionState == ConnectionState.waiting;
        return FilledButton.icon(
          onPressed: _busy || loading || snapshot.hasError
              ? null
              : () => _toggleAttendance(isInside),
          icon: _busy || loading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(isInside ? Icons.logout_rounded : Icons.how_to_reg_rounded),
          label: Text(snapshot.hasError
              ? 'Durum alınamadı'
              : isInside
                  ? 'Salondan Ayrıldım'
                  : 'Buradayım'),
        );
      },
    );
  }
}

class _ExploreRow extends StatelessWidget{
 const _ExploreRow({required this.icon,required this.title,required this.subtitle,required this.onTap});
 final IconData icon;final String title,subtitle;final VoidCallback onTap;
 @override Widget build(BuildContext context)=>InkWell(onTap:onTap,borderRadius:BorderRadius.circular(16),child:Padding(padding:const EdgeInsets.symmetric(vertical:13),child:Row(children:[
  Container(width:44,height:44,decoration:BoxDecoration(color:AppTheme.accentSoft,borderRadius:BorderRadius.circular(14)),child:Icon(icon,color:AppTheme.lime)),
  const SizedBox(width:13),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(fontWeight:FontWeight.w800)),const SizedBox(height:3),Text(subtitle,style:const TextStyle(color:AppTheme.muted,fontSize:12))])),
  const Icon(Icons.arrow_forward_ios,size:14,color:AppTheme.muted),
 ])));
}
class _DailyInsight extends StatelessWidget{
 const _DailyInsight();
 @override Widget build(BuildContext context){
  const tips=[('Isınmaya zaman ayır','Antrenmana başlamadan önce hafif tempolu hareketlerle vücudunu hazırla.'),('Tekniğe odaklan','Kontrollü ve doğru formda öğrenmek acele etmekten daha değerlidir.'),('Dinlenme de planın parçası','Yeterli dinlenme ve uyku, hareket kadar önemlidir.'),('Su molası ver','Susadığında su içmeyi ve antrenmanda mola vermeyi unutma.'),('Küçük adımlar işe yarar','Sevdiğin hafif bir hareketle başlamak da iyi bir adımdır.')];
  final tip=tips[DateTime.now().difference(DateTime(2024,1,1)).inDays%tips.length];
  return Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(color:AppTheme.panel,borderRadius:BorderRadius.circular(20)),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
   const Icon(Icons.wb_sunny_outlined,color:AppTheme.lime,size:25),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('GÜNÜN KÜÇÜK HATIRLATMASI',style:TextStyle(color:AppTheme.lime,fontSize:10,fontWeight:FontWeight.w900,letterSpacing:1)),
    const SizedBox(height:6),Text(tip.$1,style:const TextStyle(fontSize:16,fontWeight:FontWeight.w900)),const SizedBox(height:5),Text(tip.$2,style:const TextStyle(color:AppTheme.muted,height:1.4,fontSize:12)),
   ])),
  ]));
 }
}

class HomeUpdates extends StatefulWidget{
 const HomeUpdates({super.key});
 @override State<HomeUpdates> createState()=>_HomeUpdatesState();
}
class _HomeUpdatesState extends State<HomeUpdates>{
 late Future<List<Map<String,dynamic>>> _programs;
 late Future<List<Map<String,dynamic>>> _announcements;
 @override void initState(){super.initState();_load();}
 void _load(){
  final client=Supabase.instance.client;final uid=client.auth.currentUser!.id;
  final today=DateTime.now().toIso8601String().substring(0,10);
  _programs=client.from('workout_programs').select('id,name,starts_on').eq('member_id',uid).eq('active',true).lte('starts_on',today).order('starts_on').limit(3).then((r)=>List<Map<String,dynamic>>.from(r));
  _announcements=client.from('announcements').select('title,body,published_at').eq('published',true).order('published_at',ascending:false).limit(3).then((r)=>List<Map<String,dynamic>>.from(r));
 }
 String _date(dynamic raw){final d=DateTime.tryParse(raw?.toString()??'');return d==null?'Tarih bekleniyor':'${d.day.toString().padLeft(2,'0')}.${d.month.toString().padLeft(2,'0')}.${d.year}';}
 @override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  const Text('YAKLAŞAN PROGRAMLAR',style:TextStyle(color:AppTheme.lime,fontSize:11,fontWeight:FontWeight.w900,letterSpacing:1.4)),
  FutureBuilder<List<Map<String,dynamic>>>(future:_programs,builder:(context,s){
   if(s.connectionState!=ConnectionState.done)return const Padding(padding:EdgeInsets.all(12),child:LinearProgressIndicator());
   if(s.hasError)return const Padding(padding:EdgeInsets.symmetric(vertical:10),child:Text('Programlar şu anda yüklenemiyor.',style:TextStyle(color:AppTheme.muted,fontSize:12)));
   final rows=s.data??[];
   if(rows.isEmpty)return const Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text('Henüz yaklaşan bir program atanmadı. Atandığında burada göreceksin.',style:TextStyle(color:AppTheme.muted,fontSize:12)));
   return Column(children:rows.map((r)=>ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.event_note,color:AppTheme.lime),title:Text(r['name']?.toString()??'Antrenman programı'),subtitle:Text(_date(r['starts_on'])))).toList());
  }),
  const SizedBox(height:16),const Text('SALONDAN DUYURULAR',style:TextStyle(color:AppTheme.lime,fontSize:11,fontWeight:FontWeight.w900,letterSpacing:1.4)),
  FutureBuilder<List<Map<String,dynamic>>>(future:_announcements,builder:(context,s){
   if(s.connectionState!=ConnectionState.done)return const Padding(padding:EdgeInsets.all(12),child:LinearProgressIndicator());
   if(s.hasError)return const Padding(padding:EdgeInsets.symmetric(vertical:10),child:Text('Duyurular şu anda yüklenemiyor.',style:TextStyle(color:AppTheme.muted,fontSize:12)));
   final rows=s.data??[];
   if(rows.isEmpty)return const Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text('Şu anda yayınlanmış bir duyuru yok.',style:TextStyle(color:AppTheme.muted,fontSize:12)));
   return Column(children:rows.map((r)=>Container(width:double.infinity,margin:const EdgeInsets.only(top:8),padding:const EdgeInsets.symmetric(vertical:12),decoration:const BoxDecoration(border:Border(bottom:BorderSide(color:AppTheme.surfaceBorder))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(r['title']?.toString()??'Salon duyurusu',style:const TextStyle(fontWeight:FontWeight.w800)),
    if((r['body']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:4),child:Text(r['body'].toString(),maxLines:3,overflow:TextOverflow.ellipsis,style:const TextStyle(color:AppTheme.muted,fontSize:12))),
    if(r['published_at']!=null)Padding(padding:const EdgeInsets.only(top:4),child:Text(_date(r['published_at']),style:const TextStyle(color:AppTheme.lime,fontSize:10))),
   ]) )).toList());
  }),
 ]);
}
