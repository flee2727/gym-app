import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../auth/auth_providers.dart';
import 'member_dashboard_provider.dart';
import 'membership_summary_card.dart';
import '../../core/widgets/premium_widgets.dart';
import 'member_attendance_action.dart';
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
      appBar:AppBar(title: Row(children: [SvgPicture.asset('assets/branding/gym_logo.svg', width: 32, height: 32), const SizedBox(width: 8), const Expanded(child: Text('H2H FITNESS',maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(fontWeight:FontWeight.w800,letterSpacing:.4)))]),actions:[
        IconButton(tooltip:'Bildirimler',onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const NotificationInboxScreen())),icon:const Icon(Icons.notifications_outlined)),
        IconButton(tooltip:'PT ile mesajlaşma',onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const PtMessagingScreen())),icon:const Icon(Icons.chat_bubble_outline)),
        PopupMenuButton<String>(
          tooltip: 'Diğer işlemler',
          onSelected: (action) {
            if (action == 'refresh') ref.invalidate(memberDashboardProvider);
            if (action == 'logout') ref.read(authRepositoryProvider).signOut();
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'refresh', child: Text('Yenile')),
            PopupMenuItem(value: 'logout', child: Text('Çıkış yap')),
          ],
        ),
      ]),
      body:dashboard.when(
        loading:()=>const Center(child:CircularProgressIndicator()),
        error:(e,_)=>Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Text('Ana sayfa yüklenemedi.'),TextButton(onPressed:()=>ref.invalidate(memberDashboardProvider),child:const Text('Tekrar dene'))])),
        data:(data)=>RefreshIndicator(onRefresh:()async=>ref.invalidate(memberDashboardProvider),child:ListView(padding:const EdgeInsets.fromLTRB(18,12,18,28),children:[
          GymEditorialBanner(title: 'Merhaba, ${data.name}', subtitle: 'Salonun ve programların'),
          const SizedBox(height: 12),
          MembershipSummaryCard(status: data.membershipStatus, start: data.membershipStart, end: data.membershipEnd,
            onOpen: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DigitalMembershipCardScreen()))),
          const SizedBox(height: 12),
          const MemberAttendanceAction(),
          const SizedBox(height:16),
          const PremiumSectionTitle('Hızlı erişim'),
          LayoutBuilder(builder: (context, constraints) {
            final stacked = constraints.maxWidth < 300 || MediaQuery.textScalerOf(context).scale(14) > 20;
            final width = stacked ? constraints.maxWidth : (constraints.maxWidth - 10) / 2;
            return Wrap(spacing: 10, runSpacing: 10, children: [
              SizedBox(width: width, child: PremiumQuickAction(icon: Icons.calendar_view_week,
                title: 'Programım', subtitle: 'Haftalık takvim',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WeeklyServicePlanScreen())))),
              SizedBox(width: width, child: PremiumQuickAction(icon: Icons.fitness_center_outlined,
                title: 'Hareketler', subtitle: 'Kütüphane',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MovementLibraryScreen())))),
            ]);
          }),
          const SizedBox(height:20),const PremiumSectionTitle('Hızlı işlemler'),
          const SizedBox(height:8),Wrap(spacing:8,runSpacing:8,children:[
            ActionChip(avatar:const Icon(Icons.fitness_center,size:17),label:const Text('Antrenmanım'),onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const MemberWorkoutScreen()))),
            ActionChip(avatar:const Icon(Icons.playlist_add,size:17),label:const Text('Hareket kaydet'),onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const MemberExerciseLogScreen()))),
            ActionChip(avatar:const Icon(Icons.insights_outlined,size:17),label:const Text('Aktivite'),onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const DailyActivityScreen()))),
            ActionChip(avatar:const Icon(Icons.flag_outlined,size:17),label:const Text('Hedefler'),onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const MemberGrowthHubScreen()))),
            ActionChip(avatar:const Icon(Icons.restaurant_outlined,size:17),label:const Text('Beslenme'),onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const MemberNutritionScreen()))),
          ]),
          const SizedBox(height:20),const PremiumSectionTitle('Keşfet'),
          GymEditorialBanner(title: 'Hareket kütüphanesi', subtitle: 'Hareketleri ve ayrıntılarını keşfet', catalogue: true,
            onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const MovementLibraryScreen()))),
          _ExploreRow(icon:Icons.lightbulb_outline_rounded,title:'Günün önerisi',subtitle:'Kısa, uygulanabilir egzersiz ve dinlenme ipuçları.',onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const DailyTipsScreen()))),
          FutureBuilder<bool>(
            future: _canUseSportsAi(),
            builder: (context, snapshot) => snapshot.data == true
                ? _ExploreRow(icon: Icons.auto_awesome, title: 'AI spor asistanı', subtitle: 'PT programına göre genel antrenman desteği.', onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SportsAssistantScreen())))
                : const SizedBox.shrink(),
          ),
          const SizedBox(height:20),const PremiumSectionTitle('Bugünün akışı'),
          const SizedBox(height:10),const _DailyInsight(),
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

class _ExploreRow extends StatelessWidget{
 const _ExploreRow({required this.icon,required this.title,required this.subtitle,required this.onTap});
 final IconData icon;final String title,subtitle;final VoidCallback onTap;
 @override Widget build(BuildContext context)=>InkWell(onTap:onTap,borderRadius:BorderRadius.circular(16),child:Padding(padding:const EdgeInsets.symmetric(vertical:13),child:Row(children:[
  Container(width:44,height:44,decoration:BoxDecoration(color:AppTheme.panelRaised,borderRadius:BorderRadius.circular(AppTheme.radiusControl)),child:Icon(icon,color:AppTheme.lime)),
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
