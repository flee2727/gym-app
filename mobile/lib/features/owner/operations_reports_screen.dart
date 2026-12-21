import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/mix4_ui.dart';

class OperationsReportsScreen extends StatefulWidget {
  const OperationsReportsScreen({super.key, this.loadDaily, this.loadClasses});
  final Future<Map<String, dynamic>> Function(DateTime)? loadDaily;
  final Future<List<Map<String, dynamic>>> Function(DateTime)? loadClasses;
  @override State<OperationsReportsScreen> createState()=>_OperationsReportsScreenState();
}
class _OperationsReportsScreenState extends State<OperationsReportsScreen>{
  SupabaseClient get db => Supabase.instance.client;
  DateTime day=DateTime.now();
  late Future<Map<String,dynamic>> daily;
  late Future<List<Map<String,dynamic>>> classes;
  @override void initState(){super.initState();_load();}
  String _date(DateTime d)=>'${d.year}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';
  void _load(){
    daily=widget.loadDaily?.call(day) ?? db.rpc('get_reception_daily_report',params:{'report_day':_date(day)}).then((r){
      if(r is List && r.isNotEmpty)return Map<String,dynamic>.from(r.first as Map);
      if(r is Map)return Map<String,dynamic>.from(r);
      return <String,dynamic>{};
    });
    classes=widget.loadClasses?.call(day) ?? db.rpc('get_group_attendance_report',params:{'from_day':_date(day),'to_day':_date(day)})
      .then((r)=>List<Map<String,dynamic>>.from(r as List));
  }
  Future<void> _pickDay()async{
    final selected=await showDatePicker(context:context,initialDate:day,firstDate:DateTime.now().subtract(const Duration(days:365)),lastDate:DateTime.now());
    if(selected!=null){setState(()=>day=selected);setState(_load);}
  }
  Widget _metric(String title, dynamic value, IconData icon) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Mix4IconBadge(icon: icon, size: 34),
        const SizedBox(height: 10),
        Text('${value ?? 0}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(title, style: const TextStyle(fontSize: 12)),
      ]),
    ),
  );
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:mix4AppBar(
      title: 'Günlük raporlar',
      eyebrow: 'OPERASYON',
      icon: Icons.analytics_outlined,
      actions:[IconButton(onPressed:_pickDay,icon:const Icon(Icons.calendar_month_rounded)),IconButton(onPressed:()=>setState(_load),icon:const Icon(Icons.refresh_rounded))],
    ),
    body:ListView(padding:const EdgeInsets.fromLTRB(18,12,18,28),children:[
      Mix4PageHeader(
        eyebrow: 'GÜNLÜK ÖZET',
        title: 'Raporlar',
        subtitle: 'Giriş, çıkış ve grup dersi katılımını tek bakışta gör.',
        trailing: Mix4Badge(label: _date(day)),
      ),
      const SizedBox(height: 16),
      Card(child:ListTile(leading:const Icon(Icons.today_rounded),title:Text('Seçilen gün: ${_date(day)}'),subtitle:const Text('Günlük giriş/çıkış ve grup dersi özeti'),onTap:_pickDay)),
      const SizedBox(height: 18),
      const Mix4SectionTitle(title: 'Resepsiyon'),
      FutureBuilder<Map<String,dynamic>>(future:daily,builder:(c,s){
        if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();
        if(s.hasError)return const ListTile(title:Text('Günlük rapor alınamadı. Stage 11 migration ve yetkileri kontrol edin.'));
        final r=s.data??{};
        return LayoutBuilder(builder: (context, constraints) {
          final width = (constraints.maxWidth - 8) / 2;
          return Wrap(spacing: 8, runSpacing: 8, children: [
            SizedBox(width: width, child: _metric('Giriş', r['checkins_count'], Icons.login)),
            SizedBox(width: width, child: _metric('Çıkış', r['checkouts_count'], Icons.logout)),
            SizedBox(width: width, child: _metric('Tekil üye', r['unique_members'], Icons.people)),
            SizedBox(width: width, child: _metric('Şu an içeride', r['currently_inside'], Icons.groups)),
          ]);
        });
      }),
      const SizedBox(height: 22),
      const Mix4SectionTitle(title: 'Grup dersleri katılımı'),
      FutureBuilder<List<Map<String,dynamic>>>(future:classes,builder:(c,s){
        if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();
        if(s.hasError)return const ListTile(title:Text('Grup dersi raporu alınamadı.'));
        final rows=s.data??[];
        if(rows.isEmpty)return const ListTile(title:Text('Bu gün için grup dersi yok.'));
        return Column(children:rows.map((r)=>Card(child:ListTile(
          leading:const Icon(Icons.fitness_center),
          title:Text(r['class_title']?.toString()??'Grup dersi'),
          subtitle:Text('${r['starts_at']} • Kontenjan: ${r['capacity']}\nRezervasyon: ${r['booked_count']} • Katıldı: ${r['attended_count']} • Gelmedi: ${r['no_show_count']} • İptal: ${r['cancelled_count']}'),
          isThreeLine:true,
        ))).toList());
      }),
    ]),
  );
}
