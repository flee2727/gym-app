import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../staff/weekly_service_plan_screen.dart' show mondayOf, weekDayLabels;
import 'owner_staff_shifts_screen.dart';

class OwnerStaffCalendarScreen extends StatefulWidget {
  const OwnerStaffCalendarScreen({super.key});
  @override
  State<OwnerStaffCalendarScreen> createState() => _OwnerStaffCalendarScreenState();
}

class _OwnerStaffCalendarScreenState extends State<OwnerStaffCalendarScreen> {
  final _db = Supabase.instance.client;
  late DateTime _week;
  late Future<List<Map<String,dynamic>>> _events;
  String _filter = 'Tümü';
  String _date(DateTime date) => date.toIso8601String().substring(0,10);
  @override
  void initState() { super.initState(); _week = mondayOf(DateTime.now()); _events = _load(); }

  Future<List<Map<String,dynamic>>> _load() async {
    final start = _week;
    final end = DateTime(start.year,start.month,start.day+7);
    final from = start.toUtc().toIso8601String(), to = end.toUtc().toIso8601String();
    final rows = await Future.wait([
      _db.from('staff_shifts').select('staff_id,starts_at,ends_at,staff:profiles!staff_shifts_staff_id_fkey(full_name)').lt('starts_at',to).gt('ends_at',from),
      _db.from('staff_leave_requests').select('staff_id,starts_on,ends_on,status,staff:profiles!staff_leave_requests_staff_id_fkey(full_name)').eq('status','approved').lt('starts_on',_date(end)).gte('ends_on',_date(start)),
      _db.from('group_classes').select('instructor_id,title,starts_at,ends_at,staff:profiles!group_classes_instructor_id_fkey(full_name)').eq('active',true).lt('starts_at',to).gt('ends_at',from),
      _db.from('pt_appointments').select('pt_id,starts_at,ends_at,status,staff:profiles!pt_appointments_pt_id_fkey(full_name)').inFilter('status',['pending','confirmed']).lt('starts_at',to).gt('ends_at',from),
    ]).timeout(const Duration(seconds:20));
    final events = <Map<String,dynamic>>[];
    const categories = ['Vardiya','İzin','Grup dersi','Randevu'];
    for(var i=0;i<rows.length;i++) {
      for(final row in rows[i]) {
        final begins = DateTime.tryParse((i==1 ? row['starts_on'] : row['starts_at'])?.toString()??'')?.toLocal();
        final finishes = DateTime.tryParse((i==1 ? row['ends_on'] : row['ends_at'])?.toString()??'')?.toLocal();
        if(begins==null||finishes==null) continue;
        events.add({...row,'category':categories[i],'begins':begins,'finishes':i==1 ? DateTime(finishes.year,finishes.month,finishes.day+1) : finishes});
      }
    }
    events.sort((a,b)=>(a['begins'] as DateTime).compareTo(b['begins'] as DateTime));
    return events;
  }

  void _changeWeek(int delta) => setState(() { _week=DateTime(_week.year,_week.month,_week.day+7*delta); _events=_load(); });
  String _time(DateTime date) => '${date.hour.toString().padLeft(2,'0')}:${date.minute.toString().padLeft(2,'0')}';
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title:const Text('Personel takvimi')),
    body: FutureBuilder<List<Map<String,dynamic>>>(future:_events,builder:(context,snapshot){
      if(snapshot.connectionState!=ConnectionState.done) return const Center(child:CircularProgressIndicator());
      if(snapshot.hasError) return Center(child:TextButton(onPressed:()=>setState(()=>_events=_load()),child:const Text('Takvimi tekrar yükle')));
      final rows=(snapshot.data??[]).where((r)=>_filter=='Tümü'||r['category']==_filter).toList();
      return ListView(padding:const EdgeInsets.all(16),children:[
        Row(children:[IconButton(tooltip:'Önceki hafta',onPressed:()=>_changeWeek(-1),icon:const Icon(Icons.chevron_left)),Expanded(child:Text('${_week.day}.${_week.month} – ${DateTime(_week.year,_week.month,_week.day+6).day}.${DateTime(_week.year,_week.month,_week.day+6).month}',textAlign:TextAlign.center,style:Theme.of(context).textTheme.titleLarge)),IconButton(tooltip:'Sonraki hafta',onPressed:()=>_changeWeek(1),icon:const Icon(Icons.chevron_right))]),
        OutlinedButton.icon(onPressed:()async{await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const OwnerStaffShiftsScreen()));if(mounted)setState(()=>_events=_load());},icon:const Icon(Icons.edit_calendar),label:const Text('Vardiya ve izinleri düzenle')),
        Wrap(spacing:6,children:[for(final category in ['Tümü','Vardiya','İzin','Grup dersi','Randevu']) ChoiceChip(label:Text(category),selected:_filter==category,onSelected:(_)=>setState(()=>_filter=category))]),
        for(var i=0;i<7;i++) ..._dayRows(DateTime(_week.year,_week.month,_week.day+i),weekDayLabels[i],rows),
      ]);
    }),
  );

  List<Widget> _dayRows(DateTime day,String label,List<Map<String,dynamic>> events) {
    final tomorrow=DateTime(day.year,day.month,day.day+1);
    final visible=events.where((e)=>(e['begins'] as DateTime).isBefore(tomorrow)&&(e['finishes'] as DateTime).isAfter(day));
    return [Padding(padding:const EdgeInsets.only(top:18,bottom:5),child:Text('$label • ${day.day}.${day.month}',style:Theme.of(context).textTheme.titleMedium)),if(visible.isEmpty)const Padding(padding:EdgeInsets.all(8),child:Text('Planlanmış işlem yok.')),for(final e in visible) Card(child:ListTile(leading:const Icon(Icons.event_note),title:Text('${e['category']} • ${(e['staff'] as Map?)?['full_name']??'Personel'}'),subtitle:Text(e['category']=='İzin'?'Tüm gün':'${_time(e['begins'] as DateTime)} – ${_time(e['finishes'] as DateTime)}${e['title']==null?'':' • ${e['title']}'}')))];
  }
}
