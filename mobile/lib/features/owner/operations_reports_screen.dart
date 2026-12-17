import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class OperationsReportsScreen extends StatefulWidget {
  const OperationsReportsScreen({super.key});
  @override State<OperationsReportsScreen> createState()=>_OperationsReportsScreenState();
}
class _OperationsReportsScreenState extends State<OperationsReportsScreen>{
  final db=Supabase.instance.client;
  DateTime day=DateTime.now();
  late Future<Map<String,dynamic>> daily;
  late Future<List<Map<String,dynamic>>> classes;
  late Future<List<Map<String,dynamic>>> weekly;
  @override void initState(){super.initState();_load();}
  String _date(DateTime d)=>'${d.year}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';
  void _load(){
    daily=db.rpc('get_reception_daily_report',params:{'report_day':_date(day)}).then((r){
      if(r is List && r.isNotEmpty)return Map<String,dynamic>.from(r.first as Map);
      if(r is Map)return Map<String,dynamic>.from(r);
      return <String,dynamic>{};
    });
    classes=db.rpc('get_group_attendance_report',params:{'from_day':_date(day),'to_day':_date(day)})
      .then((r)=>List<Map<String,dynamic>>.from(r as List));
    weekly=_loadWeeklyAttendance();
  }

  Future<List<Map<String,dynamic>>> _loadWeeklyAttendance() async {
    final today=DateTime.now();
    final days=List.generate(7,(i)=>DateTime(today.year,today.month,today.day-6+i));
    final reports=await Future.wait(days.map((d)=>db.rpc(
      'get_reception_daily_report',
      params:{'report_day':_date(d)},
    )));
    return List.generate(days.length,(i){
      final value=reports[i];
      final report=value is List && value.isNotEmpty
        ? Map<String,dynamic>.from(value.first as Map)
        : value is Map ? Map<String,dynamic>.from(value) : <String,dynamic>{};
      final count=report['checkins_count'];
      return {'day':days[i],'count':count is num ? count.toInt() : int.tryParse('$count') ?? 0};
    });
  }
  Future<void> _pickDay()async{
    final selected=await showDatePicker(context:context,initialDate:day,firstDate:DateTime.now().subtract(const Duration(days:365)),lastDate:DateTime.now());
    if(selected!=null){setState(()=>day=selected);setState(_load);}
  }
  Widget _metric(String title,dynamic value,IconData icon)=>Expanded(child:Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(children:[Icon(icon),const SizedBox(height:6),Text('${value??0}',style:Theme.of(context).textTheme.headlineSmall),Text(title,textAlign:TextAlign.center)]))));
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Günlük operasyon raporları'),actions:[IconButton(onPressed:_pickDay,icon:const Icon(Icons.calendar_month)),IconButton(onPressed:()=>setState(_load),icon:const Icon(Icons.refresh))]),
    body:ListView(padding:const EdgeInsets.all(16),children:[
      Card(child:ListTile(leading:const Icon(Icons.today),title:Text('Seçilen gün: ${_date(day)}'),subtitle:const Text('Günlük giriş/çıkış ve grup dersi özeti'),onTap:_pickDay)),
      Text('Resepsiyon',style:Theme.of(context).textTheme.titleLarge),
      FutureBuilder<Map<String,dynamic>>(future:daily,builder:(c,s){
        if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();
        if(s.hasError)return const ListTile(title:Text('Günlük rapor alınamadı. Stage 11 migration ve yetkileri kontrol edin.'));
        final r=s.data??{};
        return Row(children:[
          _metric('Giriş',r['checkins_count'],Icons.login),
          _metric('Çıkış',r['checkouts_count'],Icons.logout),
          _metric('Tekil üye',r['unique_members'],Icons.people),
          _metric('Şu an içeride',r['currently_inside'],Icons.groups),
        ]);
      }),
      const Divider(height:32),
      Text('Son 7 gün salon girişleri',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
      FutureBuilder<List<Map<String,dynamic>>>(future:weekly,builder:(c,s){
        if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();
        if(s.hasError)return const ListTile(title:Text('Haftalık katılım trendi alınamadı.'));
        final rows=s.data??[];
        final total=rows.fold<int>(0,(sum,r)=>sum+(r['count'] as int? ?? 0));
        final maximum=rows.fold<int>(0,(m,r)=>m>((r['count'] as int? ?? 0))?m:(r['count'] as int? ?? 0));
        const weekdays=['Pzt','Sal','Çar','Per','Cum','Cmt','Paz'];
        return Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(
          crossAxisAlignment:CrossAxisAlignment.start,
          children:[
            Text('${total} toplam giriş',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w800)),
            const SizedBox(height:10),
            ...rows.map((r){
              final d=r['day'] as DateTime;
              final count=r['count'] as int? ?? 0;
              final label='${weekdays[d.weekday-1]} ${d.day.toString().padLeft(2,'0')}.${d.month.toString().padLeft(2,'0')}';
              return Padding(padding:const EdgeInsets.symmetric(vertical:5),child:Row(children:[
                SizedBox(width:78,child:Text(label,style:const TextStyle(fontSize:11))),
                Expanded(child:LinearProgressIndicator(
                  value:maximum==0?0:count/maximum,
                  minHeight:8,
                  borderRadius:BorderRadius.circular(8),
                  backgroundColor:Theme.of(context).colorScheme.surfaceContainerHighest,
                )),
                const SizedBox(width:10),
                SizedBox(width:28,child:Text('${count}',textAlign:TextAlign.end,style:const TextStyle(fontWeight:FontWeight.w800))),
              ]));
            }),
          ],
        )));
      }),
      const Divider(height:32),
      Text('Grup dersleri katılımı',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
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
