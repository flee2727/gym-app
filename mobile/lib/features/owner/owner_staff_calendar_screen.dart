import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../staff/weekly_service_plan_screen.dart' show mondayOf, weekDayLabels;
import 'owner_staff_shifts_screen.dart';
import '../staff/pt_appointments_screen.dart';
import '../staff/staff_availability_manage_screen.dart';

class OwnerStaffCalendarScreen extends StatefulWidget {
  const OwnerStaffCalendarScreen({super.key, this.ownerControls = true, this.ptControls = false, this.availabilityControls = false});
  final bool ownerControls, ptControls, availabilityControls;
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
  void initState() { super.initState(); _week = mondayOf(DateTime.now().toUtc().add(const Duration(hours:3))); _events = _load(); }

  Future<List<Map<String,dynamic>>> _load() async {
    final start = _week;
    final end = DateTime(start.year,start.month,start.day+7);
    final raw = await _db.rpc('team_staff_calendar', params: {
      'from_day': _date(start), 'to_day': _date(end),
    }).timeout(const Duration(seconds: 20));
    final events = <Map<String,dynamic>>[];
    for (final value in raw as List) {
      final row = Map<String,dynamic>.from(value as Map);
      final begins = DateTime.tryParse(row['begins']?.toString() ?? '')?.toUtc().add(const Duration(hours:3));
      final finishes = DateTime.tryParse(row['finishes']?.toString() ?? '')?.toUtc().add(const Duration(hours:3));
      if (begins == null || finishes == null) continue;
      // Represent salon-local dates consistently even on devices abroad.
      events.add({...row, 'begins': DateTime(begins.year,begins.month,begins.day,begins.hour,begins.minute),
        'finishes': DateTime(finishes.year,finishes.month,finishes.day,finishes.hour,finishes.minute)});
    }
    return events;
  }

  void _changeWeek(int delta) => setState(() { _week=DateTime(_week.year,_week.month,_week.day+7*delta); _events=_load(); });
  String _time(DateTime date) => '${date.hour.toString().padLeft(2,'0')}:${date.minute.toString().padLeft(2,'0')}';
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title:const Text('Personel takvimi'), actions: [IconButton(onPressed: () => setState(() => _events = _load()), icon: const Icon(Icons.refresh))]),
    body: FutureBuilder<List<Map<String,dynamic>>>(future:_events,builder:(context,snapshot){
      if(snapshot.connectionState!=ConnectionState.done) return const Center(child:CircularProgressIndicator());
      if(snapshot.hasError) return Center(child:TextButton(onPressed:()=>setState(()=>_events=_load()),child:const Text('Takvimi tekrar yükle')));
      final rows=(snapshot.data??[]).where((r)=>_filter=='Tümü'||r['category']==_filter).toList();
      return ListView(padding:const EdgeInsets.all(16),children:[
        Row(children:[IconButton(tooltip:'Önceki hafta',onPressed:()=>_changeWeek(-1),icon:const Icon(Icons.chevron_left)),Expanded(child:Text('${_week.day}.${_week.month} – ${DateTime(_week.year,_week.month,_week.day+6).day}.${DateTime(_week.year,_week.month,_week.day+6).month}',textAlign:TextAlign.center,style:Theme.of(context).textTheme.titleLarge)),IconButton(tooltip:'Sonraki hafta',onPressed:()=>_changeWeek(1),icon:const Icon(Icons.chevron_right))]),
        if(widget.ownerControls) OutlinedButton.icon(onPressed:()async{await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const OwnerStaffShiftsScreen()));if(mounted)setState(()=>_events=_load());},icon:const Icon(Icons.edit_calendar),label:const Text('Vardiya ve izinleri düzenle')),
        if(widget.ptControls) FilledButton.icon(onPressed: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PtAppointmentsScreen()));
          if (mounted) setState(() => _events = _load());
        }, icon: const Icon(Icons.event_available), label: const Text('Randevularımı yönet')),
        if(widget.availabilityControls) OutlinedButton.icon(onPressed: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StaffAvailabilityManageScreen()));
          if (mounted) setState(() => _events = _load());
        }, icon: const Icon(Icons.schedule), label: const Text('Çalışma saatlerim')),
        Wrap(spacing:6,children:[for(final category in ['Tümü','Vardiya','İzin','Grup dersi','Randevu']) ChoiceChip(label:Text(category),selected:_filter==category,onSelected:(_)=>setState(()=>_filter=category))]),
        for(var i=0;i<7;i++) ..._dayRows(DateTime(_week.year,_week.month,_week.day+i),weekDayLabels[i],rows),
      ]);
    }),
  );

  List<Widget> _dayRows(DateTime day,String label,List<Map<String,dynamic>> events) {
    final tomorrow=DateTime(day.year,day.month,day.day+1);
    final visible=events.where((e)=>(e['begins'] as DateTime).isBefore(tomorrow)&&(e['finishes'] as DateTime).isAfter(day));
    return [Padding(padding:const EdgeInsets.only(top:18,bottom:5),child:Text('$label • ${day.day}.${day.month}',style:Theme.of(context).textTheme.titleMedium)),if(visible.isEmpty)const Padding(padding:EdgeInsets.all(8),child:Text('Planlanmış işlem yok.')),for(final e in visible) Card(child:ListTile(leading:const Icon(Icons.event_note),title:Text('${e['category']} • ${e['staff_name']??'Personel'}'),subtitle:Text(e['category']=='İzin'?'Tüm gün':'${_time(e['begins'] as DateTime)} – ${_time(e['finishes'] as DateTime)}${e['title']==null?'':' • ${e['title']}'}')))];
  }
}
