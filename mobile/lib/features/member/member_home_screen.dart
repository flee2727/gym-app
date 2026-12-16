import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../auth/auth_providers.dart';
import 'member_dashboard_provider.dart';
import 'member_notifications_screen.dart';
import 'member_sport_features_screen.dart';
import 'member_workout_screen.dart';
import 'member_nutrition_screen.dart';

class MemberHomeScreen extends ConsumerWidget {
  const MemberHomeScreen({super.key});

  Future<void> _showQr(BuildContext context) async {
    try {
      final response = await Supabase.instance.client.functions.invoke('qr-gateway', body: {'action': 'create'});
      if (response.status != 200 || response.data is! Map || response.data['token'] == null) throw StateError('QR oluşturulamadı.');
      final token = response.data['token'] as String;
      if (!context.mounted) return;
      await showDialog<void>(context: context, builder: (context) => AlertDialog(
        title: const Text('Giriş QR kodun'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          QrImageView(data: token, size: 220, backgroundColor: Colors.white),
          const SizedBox(height: 12),
          const Text('Bu kod 30 saniye geçerlidir ve yalnızca bir kez kullanılabilir.'),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Kapat'))],
      ));
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('QR oluşturulamadı. Aktif üyeliğini ve QR servisini kontrol et.')));
    }
  }

  @override
  Widget build(BuildContext context,WidgetRef ref){
    final dashboard=ref.watch(memberDashboardProvider);
    return Scaffold(
      appBar:AppBar(title:const Text('H2H FITNESS',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:1)),actions:[
        IconButton(tooltip:'Bildirimler',onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const NotificationInboxScreen())),icon:const Icon(Icons.notifications_outlined)),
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
          const SizedBox(height:22),
          Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(gradient:const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xFF29445A),Color(0xFF111D2C)]),borderRadius:BorderRadius.circular(25),border:Border.all(color:AppTheme.lime.withValues(alpha:.3))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Row(children:[const Icon(Icons.workspace_premium_outlined,color:AppTheme.lime),const SizedBox(width:8),const Expanded(child:Text('ÜYELİK DURUMU',style:TextStyle(color:AppTheme.lime,fontWeight:FontWeight.w900,fontSize:11,letterSpacing:1.3))),Text(data.remainingDays==null?'Kayıt yok':'Aktif',style:const TextStyle(color:Colors.white70,fontSize:11))]),
            const SizedBox(height:12),Text(data.remainingDays==null?'Üyelik bilgini burada takip et':'${data.remainingDays} gün',style:const TextStyle(fontSize:28,fontWeight:FontWeight.w900)),
            Text(data.remainingDays==null?'Üyelik kaydı eklendiğinde otomatik görünür.':'üyeliğinin bitmesine kalan süre',style:const TextStyle(color:Colors.white70,fontSize:12)),
            const SizedBox(height:14),Row(children:[
              Expanded(child:OutlinedButton.icon(onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const DigitalMembershipCardScreen())),icon:const Icon(Icons.badge_outlined),label:const Text('Üyelik kartım'))),
              const SizedBox(width:10),Expanded(child:FilledButton.icon(onPressed:()=>_showQr(context),icon:const Icon(Icons.qr_code_2),label:const Text('Giriş QR'))),
            ]),
          ]),
          const SizedBox(height:24),const Text('KEŞFET',style:TextStyle(color:AppTheme.lime,fontSize:11,fontWeight:FontWeight.w900,letterSpacing:1.5)),
          _ExploreRow(icon:Icons.accessibility_new_rounded,title:'Hareket kütüphanesi',subtitle:'Hangi hareket hangi kas grubunu çalıştırır?',onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const MovementLibraryScreen()))),
          _ExploreRow(icon:Icons.lightbulb_outline_rounded,title:'Günün önerisi',subtitle:'Kısa, uygulanabilir egzersiz ve dinlenme ipuçları.',onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const DailyTipsScreen()))),
          _ExploreRow(icon:Icons.auto_awesome,title:'AI spor asistanı',subtitle:'Programını anlamana ve iyi alışkanlıklar kurmana yardım eder.',onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const SportsAssistantScreen()))),
          const SizedBox(height:20),const Text('BUGÜNÜN AKIŞI',style:TextStyle(color:AppTheme.lime,fontSize:11,fontWeight:FontWeight.w900,letterSpacing:1.5)),
          const SizedBox(height:10),const _DailyInsight(),
          const SizedBox(height:22),const Text('ÜYE ALANIN',style:TextStyle(color:AppTheme.lime,fontSize:11,fontWeight:FontWeight.w900,letterSpacing:1.5)),
          const SizedBox(height:8),Wrap(spacing:8,runSpacing:8,children:[
            ActionChip(avatar:const Icon(Icons.fitness_center,size:17),label:const Text('Antrenmanım'),onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const MemberWorkoutScreen()))),
            ActionChip(avatar:const Icon(Icons.insights_outlined,size:17),label:const Text('Aktivite'),onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const DailyActivityScreen()))),
            ActionChip(avatar:const Icon(Icons.flag_outlined,size:17),label:const Text('Hedefler'),onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const MemberGrowthHubScreen()))),
            ActionChip(avatar:const Icon(Icons.restaurant_outlined,size:17),label:const Text('Beslenme'),onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const MemberNutritionScreen()))),
          ]),
          if(data.occupancyPercent!=null)Padding(padding:const EdgeInsets.only(top:16),child:Text('Salon doluluğu %${data.occupancyPercent}',style:const TextStyle(color:AppTheme.muted,fontSize:12))),
          if(data.error!=null)Padding(padding:const EdgeInsets.only(top:8),child:Text(data.error!,style:TextStyle(color:Theme.of(context).colorScheme.error,fontSize:12))),
        ])),
      ),
    );
  }

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.icon, required this.title, required this.value, required this.hint});
  final IconData icon;
  final String title, value, hint;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: AppTheme.panel, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF263650))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: AppTheme.lime, size: 23),
      const SizedBox(height: 14),
      Text(value, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900)),
      const SizedBox(height: 3),
      Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
      Text(hint, style: const TextStyle(color: AppTheme.muted, fontSize: 10)),
    ]),
  );
}

class _HomeActionCard extends StatelessWidget {
  const _HomeActionCard({required this.icon, required this.title, required this.subtitle, required this.label, required this.onTap});
  final IconData icon;
  final String title, subtitle, label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Container(width: 48, height: 48,
            decoration: BoxDecoration(color: AppTheme.accentSoft, borderRadius: BorderRadius.circular(15)),
            child: Icon(icon, color: AppTheme.lime, size: 25)),
          const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(color: AppTheme.muted, fontSize: 12, height: 1.3)),
            const SizedBox(height: 8),
            Text(label.toUpperCase(), style: const TextStyle(color: AppTheme.lime, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: .6)),
          ])),
          const Icon(Icons.arrow_forward_ios, size: 15, color: AppTheme.muted),
        ]),
      ),
    ),
  );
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
