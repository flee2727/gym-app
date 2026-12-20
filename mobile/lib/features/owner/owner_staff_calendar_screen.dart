import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../staff/weekly_service_plan_screen.dart' show mondayOf, weekDayLabels;
import 'owner_staff_shifts_screen.dart';
import 'staff_calendar_view.dart';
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
  late DateTime _day;
  late Future<List<Map<String,dynamic>>> _events;
  String _filter = 'Tümü', _staff = '', _mode = 'Hafta';
  Future<List<Map<String,dynamic>>>? _presence;
  String _ptFilter = 'Tümü';
  DateTime get _week => mondayOf(_day);
  DateTime _today() { final d=DateTime.now().toUtc().add(const Duration(hours:3)); return DateTime(d.year,d.month,d.day); }
  String _date(DateTime date) => date.toIso8601String().substring(0,10);
  @override
  void initState() { super.initState(); _day = _today(); if(widget.ownerControls) _mode = 'Gün'; _events = _load(); if(widget.ownerControls) _presence = _loadPresence(); }

  Future<List<Map<String,dynamic>>> _load() async {
    final start = _mode=='Ay'?DateTime(_day.year,_day.month):_week;
    final end = _mode=='Ay'?DateTime(_day.year,_day.month+1):DateTime(start.year,start.month,start.day+7);
    final windows = <Future<dynamic>>[];
    for(var d=start;d.isBefore(end);d=DateTime(d.year,d.month,d.day+7)){
      final next=DateTime(d.year,d.month,d.day+7);
      windows.add(_db.rpc('team_staff_calendar',params:{'from_day':_date(d),'to_day':_date(next.isAfter(end)?end:next)}));
    }
    final raw=await Future.wait(windows).timeout(const Duration(seconds:20));
    final events=<Map<String,dynamic>>[];
    final seen=<String>{};
    for(final chunk in raw) {
      for(final value in chunk as List){
        final row=Map<String,dynamic>.from(value as Map);
        // A long leave can appear in more than one seven-day RPC window.
        final key=row.entries.map((e)=>'${e.key}:${e.value}').join('|');
        if(!seen.add(key)) continue;
        final begins=DateTime.tryParse(row['begins']?.toString()??'')?.toUtc().add(const Duration(hours:3));
        final finishes=DateTime.tryParse(row['finishes']?.toString()??'')?.toUtc().add(const Duration(hours:3));
        if(begins==null||finishes==null) continue;
        events.add({...row,'begins':DateTime(begins.year,begins.month,begins.day,begins.hour,begins.minute),
          'finishes':DateTime(finishes.year,finishes.month,finishes.day,finishes.hour,finishes.minute)});
      }
    }
    return events;
  }
  Future<List<Map<String,dynamic>>> _loadPresence() async {
    final data=await Future.wait([
      _db.from('profiles').select('id,full_name').eq('role','pt').order('full_name'),
      _db.from('staff_presence').select('staff_id').isFilter('checked_out_at',null),
    ]).timeout(const Duration(seconds:15));
    final active=data[1].map((r)=>r['staff_id']).toSet();
    return [for(final row in data[0]) {...row,'present':active.contains(row['id'])}];
  }
  void _reload()=>setState((){_events=_load();if(widget.ownerControls)_presence=_loadPresence();});
  void _navigate(int delta)=>setState((){
    _day=_mode=='Ay'?DateTime(_day.year,_day.month+delta):DateTime(_day.year,_day.month,_day.day+delta*(_mode=='Gün'?1:7));
    _events=_load();
  });
  void _setMode(String mode)=>setState((){_mode=mode;_events=_load();});
  Future<void> _open(Widget page) async {await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>page)); if(mounted)_reload();}
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Personel takvimi'),actions:[
      IconButton(tooltip:'Bugün',onPressed:()=>setState((){_day=_today();_events=_load();}),icon:const Icon(Icons.today)),
      IconButton(tooltip:'Yenile',onPressed:_reload,icon:const Icon(Icons.refresh)),
    ]),
    body:FutureBuilder<List<Map<String,dynamic>>>(future:_events,builder:(context,snapshot){
      final all=snapshot.data??[];
      final names=all.map((r)=>r['staff_name']?.toString()??'Personel').toSet().toList()..sort();
      final currentStaff=names.contains(_staff)?_staff:'';
      final rows=all.where((r)=>(_filter=='Tümü'||r['category']==_filter)&&(currentStaff.isEmpty||r['staff_name']==currentStaff)).toList();
      final range=_mode=='Ay'?'${_day.month.toString().padLeft(2,'0')} / ${_day.year}':_mode=='Gün'? '${calendarDate(_day)}.${_day.year}':'${calendarDate(_week)} – ${calendarDate(DateTime(_week.year,_week.month,_week.day+6))}';
      return ListView(padding:const EdgeInsets.all(16),children:[
        Wrap(spacing:8,runSpacing:8,children:[
          if(widget.ownerControls) OutlinedButton.icon(onPressed:()=>_open(const OwnerStaffShiftsScreen()),icon:const Icon(Icons.edit_calendar),label:const Text('Vardiya ve izin')),
          if(widget.ownerControls) FilledButton.icon(onPressed:()=>_open(const PtAppointmentsScreen(ownerView:true)),icon:const Icon(Icons.event_available),label:const Text('Dersleri yönet')),
          if(widget.ptControls) FilledButton.icon(onPressed:()=>_open(const PtAppointmentsScreen()),icon:const Icon(Icons.event_available),label:const Text('Randevularım')),
          if(widget.availabilityControls) OutlinedButton.icon(onPressed:()=>_open(const StaffAvailabilityManageScreen()),icon:const Icon(Icons.schedule),label:const Text('Çalışma saatlerim')),
        ]),
        if(widget.ownerControls) FutureBuilder<List<Map<String,dynamic>>>(future:_presence,builder:(context,s){
          if(s.connectionState!=ConnectionState.done)return const SizedBox.shrink();
          if(s.hasError) return Card(child:ListTile(title:const Text('Yoklama bilgisi alınamadı.'),trailing:TextButton(onPressed:_reload,child:const Text('Tekrar dene'))));
          if(snapshot.connectionState!=ConnectionState.done || snapshot.hasError) return const SizedBox.shrink();
          return _ptOverview(s.data??[],all);
        }),
        const SizedBox(height:12),
        Row(children:[
          IconButton(tooltip:'Önceki',onPressed:()=>_navigate(-1),icon:const Icon(Icons.chevron_left)),
          Expanded(child:Text(range,textAlign:TextAlign.center,style:Theme.of(context).textTheme.titleLarge)),
          IconButton(tooltip:'Sonraki',onPressed:()=>_navigate(1),icon:const Icon(Icons.chevron_right)),
        ]),
        Wrap(spacing:8,children:[for(final m in ['Gün','Hafta','Ay']) ChoiceChip(label:Text(m),selected:_mode==m,onSelected:(_)=>_setMode(m))]),
        const SizedBox(height:12),
        if(snapshot.connectionState!=ConnectionState.done) const Center(child:Padding(padding:EdgeInsets.all(32),child:CircularProgressIndicator()))
        else if(snapshot.hasError) Card(child:ListTile(title:const Text('Takvim yüklenemedi'),trailing:TextButton(onPressed:_reload,child:const Text('Tekrar dene'))))
        else ...[
          DropdownButtonFormField<String>(key:ValueKey(currentStaff),initialValue:currentStaff,isExpanded:true,
            decoration:const InputDecoration(labelText:'Personel filtresi'),
            items:[const DropdownMenuItem(value:'',child:Text('Tüm personel')),for(final name in names) DropdownMenuItem(value:name,child:Text(name,overflow:TextOverflow.ellipsis))],
            onChanged:(v)=>setState(()=>_staff=v??'')),
          const SizedBox(height:10),
          Wrap(spacing:6,runSpacing:4,children:[for(final c in ['Tümü','Randevu','Grup dersi','Vardiya','İzin']) ChoiceChip(label:Text(c),selected:_filter==c,onSelected:(_)=>setState(()=>_filter=c))]),
          const SizedBox(height:12),
          _summary(_mode=='Gün'?calendarEventsOn(_day,rows):rows),
          const SizedBox(height:16),
          if(_mode=='Ay') _month(rows)
          else if(_mode=='Hafta') LayoutBuilder(builder:(context,box)=>box.maxWidth>=1000?_weekGrid(rows):Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[for(var i=0;i<7;i++) _dayChip(DateTime(_week.year,_week.month,_week.day+i),rows)])),
            const SizedBox(height:12),..._dayList(_day,rows),
          ]))
          else ..._dayList(_day,rows),
        ],
      ]);
    }),
  );
  Widget _ptOverview(List<Map<String,dynamic>> staff,List<Map<String,dynamic>> events) {
    final utc=DateTime.now().toUtc().add(const Duration(hours:3));
    final now=DateTime(utc.year,utc.month,utc.day,utc.hour,utc.minute);
    final today=_date(now)==_date(_day);
    final cards=<Map<String,dynamic>>[];
    for(final person in staff) {
      final name=person['full_name']?.toString()??'PT';
      final lessons=calendarEventsOn(_day,events.where((e)=>
        (e['staff_id']!=null?e['staff_id']==person['id']:e['staff_name']==name) &&
        (e['category']=='Randevu'||e['category']=='Grup dersi') && e['status']=='confirmed').toList());
      final current=today?lessons.where((e)=>!(e['begins'] as DateTime).isAfter(now)&&(e['finishes'] as DateTime).isAfter(now)).firstOrNull:null;
      final next=lessons.where((e)=>!today||(e['begins'] as DateTime).isAfter(now)).firstOrNull;
      final status=!today?'Plan':current!=null?'Planlı ders':person['present']==true?'Salonda':'Aktif giriş yok';
      cards.add({'name':name,'status':status,'current':current,'next':next,'lessons':lessons,'present':person['present']==true});
    }
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Antrenör programları',style:Theme.of(context).textTheme.titleLarge),
      const SizedBox(height:8),
      if(today) Wrap(spacing:8,runSpacing:8,children:[
        _stat('Salonda',cards.where((c)=>c['present']==true).length,AppTheme.success),
        _stat('Planlı ders',cards.where((c)=>c['current']!=null).length,AppTheme.orange),
        _stat('Ders planı yok',cards.where((c)=>c['present']==true&&c['current']==null).length,AppTheme.muted),
      ]),
      const SizedBox(height:8),
      if(today) Wrap(spacing:6,children:[for(final f in ['Tümü','Planlı ders','Salonda','Aktif giriş yok']) ChoiceChip(label:Text(f),selected:_ptFilter==f,onSelected:(_)=>setState(()=>_ptFilter=f))]),
      if(cards.isEmpty) const Text('Kayıtlı PT yok.'),
      for(final card in cards.where((c)=>!today||_ptFilter=='Tümü'||c['status']==_ptFilter))
        Card(child:ExpansionTile(
          leading:CircleAvatar(child:Text((card['name'] as String).isEmpty?'PT':(card['name'] as String).substring(0,1))),
          title:Text(card['name'] as String,style:const TextStyle(fontWeight:FontWeight.bold)),
          subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(card['status'] as String,style:TextStyle(color:card['current']!=null?AppTheme.orange:card['present']==true?AppTheme.success:AppTheme.muted)),
            if(card['current']!=null) _lessonLine('Şu an planlı',card['current'] as Map<String,dynamic>),
            if(card['next']!=null) _lessonLine('Sonraki',card['next'] as Map<String,dynamic>)
            else const Text('Sonraki onaylı ders yok'),
          ]),
          children:[for(final e in card['lessons'] as List<Map<String,dynamic>>) StaffCalendarEventCard(row:e)],
        )),
    ]);
  }
  Widget _lessonLine(String label,Map<String,dynamic> e)=>Padding(
    padding:const EdgeInsets.only(top:6),
    child:Text('$label: ${calendarTime(e['begins'] as DateTime)} – ${calendarTime(e['finishes'] as DateTime)} · ${e['title']??e['category']}'),
  );
  Widget _summary(List<Map<String,dynamic>> rows)=>Wrap(spacing:8,runSpacing:8,children:[
    _stat('Onaylı ders',rows.where((r)=>r['category']=='Randevu'&&r['status']=='confirmed').length,AppTheme.success),
    _stat('Bekleyen',rows.where((r)=>r['status']=='pending').length,AppTheme.warning),
    _stat('Grup dersi',rows.where((r)=>r['category']=='Grup dersi').length,const Color(0xFF9DC8F5)),
  ]);
  Widget _stat(String label,int value,Color color)=>Container(padding:const EdgeInsets.symmetric(horizontal:14,vertical:10),decoration:BoxDecoration(color:AppTheme.panel,borderRadius:BorderRadius.circular(10),border:Border.all(color:AppTheme.surfaceBorder)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('$value',style:TextStyle(color:color,fontSize:22,fontWeight:FontWeight.w800)),Text(label)]));
  Widget _dayChip(DateTime day,List<Map<String,dynamic>> rows)=>Padding(padding:const EdgeInsets.only(right:5),child:ChoiceChip(label:Text('${weekDayLabels[day.weekday-1].substring(0,3)} ${day.day} · ${calendarEventsOn(day,rows).length}'),selected:_date(day)==_date(_day),onSelected:(_)=>setState(()=>_day=day)));
  List<Widget> _dayList(DateTime day,List<Map<String,dynamic>> rows) {
    final events=calendarEventsOn(day,rows);
    return [Text('${weekDayLabels[day.weekday-1]} · ${calendarDate(day)}',style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:8),
      if(events.isEmpty) const Card(child:Padding(padding:EdgeInsets.all(16),child:Text('Planlanmış işlem yok.'))),
      for(final event in events) StaffCalendarEventCard(row:event)];
  }
  Widget _weekGrid(List<Map<String,dynamic>> rows)=>Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
    for(var i=0;i<7;i++) Expanded(child:Padding(padding:const EdgeInsets.only(right:5),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(weekDayLabels[i],style:const TextStyle(fontWeight:FontWeight.bold)),Text(calendarDate(DateTime(_week.year,_week.month,_week.day+i))),const Divider(),
      for(final e in calendarEventsOn(DateTime(_week.year,_week.month,_week.day+i),rows)) StaffCalendarEventCard(row:e),
    ]))),
  ]);
  Widget _month(List<Map<String,dynamic>> rows) {
    final first=DateTime(_day.year,_day.month);
    final count=DateTime(_day.year,_day.month+1,0).day;
    return Column(children:[
      Row(children:[for(final label in ['Pzt','Sal','Çar','Per','Cum','Cmt','Paz']) Expanded(child:Center(child:Text(label)))]),
      GridView.builder(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:7,mainAxisSpacing:4,crossAxisSpacing:4,mainAxisExtent:72),itemCount:count+first.weekday-1,itemBuilder:(context,index){
        final n=index-first.weekday+2;
        if(n<1)return const SizedBox.shrink();
        final day=DateTime(first.year,first.month,n);
        final total=calendarEventsOn(day,rows).length;
        return Material(color:AppTheme.panel,borderRadius:BorderRadius.circular(8),child:InkWell(onTap:()=>setState((){_day=day;_mode='Gün';_events=_load();}),child:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[Text('$n'),if(total>0) Text('$total',style:const TextStyle(color:AppTheme.orange,fontWeight:FontWeight.bold))]))));
      }),
    ]);
  }
}
