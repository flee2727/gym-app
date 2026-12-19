import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const weekDayLabels = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];
const serviceSlotLabels = ['', 'PT görüşmesi', 'Salon randevusu', 'Diyetisyen görüşmesi', 'Takip görüşmesi'];

DateTime mondayOf(DateTime date) => DateTime(date.year, date.month, date.day - date.weekday + 1);
String _date(DateTime date) => date.toIso8601String().substring(0, 10);
const planMonthLabels = ['Ocak','Şubat','Mart','Nisan','Mayıs','Haziran','Temmuz','Ağustos','Eylül','Ekim','Kasım','Aralık'];

List<DateTime> serviceMonthWeeks(DateTime month) {
  final first = DateTime(month.year, month.month);
  final next = DateTime(month.year, month.month + 1);
  return [for (var week = mondayOf(first); week.isBefore(next); week = DateTime(week.year,week.month,week.day+7)) week];
}
bool serviceDayInMonth(DateTime week, int index, DateTime month) {
  final day = DateTime(week.year,week.month,week.day+index);
  return day.year == month.year && day.month == month.month;
}
Map<String,List<String>> serviceMonthWeekValues(DateTime week,DateTime month,List<String> days,List<String> times) => {
  'days': [for(var i=0;i<7;i++) serviceDayInMonth(week,i,month)?days[i]:''],
  'times': [for(var i=0;i<7;i++) serviceDayInMonth(week,i,month)?times[i]:''],
};

String _roleLabel(dynamic role) => switch (role) {
  'owner' => 'Salon yönetimi',
  'pt' => 'Antrenör',
  'dietitian' => 'Diyetisyen',
  _ => 'Personel',
};

class WeeklyServicePlanScreen extends StatefulWidget {
  const WeeklyServicePlanScreen({super.key, this.memberId, this.memberName, this.canEdit = false});
  final String? memberId;
  final String? memberName;
  final bool canEdit;

  @override
  State<WeeklyServicePlanScreen> createState() => _WeeklyServicePlanScreenState();
}

class _WeeklyServicePlanScreenState extends State<WeeklyServicePlanScreen> {
  final _db = Supabase.instance.client;
  late DateTime _month;
  late Future<List<Map<String, dynamic>>> _plans;
  String? get _memberId => widget.memberId ?? _db.auth.currentUser?.id;

  @override
  void initState() {
    super.initState();
    final today=DateTime.now().toUtc().add(const Duration(hours:3));
    _month=DateTime(today.year,today.month);
    _plans = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final member = _memberId;
    if (member == null) throw StateError('Oturum gerekli');
    final weeks=serviceMonthWeeks(_month);
    return List<Map<String, dynamic>>.from(await _db.from('weekly_service_plans')
      .select('id,created_by,creator_role,week_start,days,times')
      .eq('member_id', member).gte('week_start', _date(weeks.first)).lte('week_start',_date(weeks.last))
      .order('week_start').order('created_at').timeout(const Duration(seconds: 15)));
  }

  void _changeMonth(int delta) => setState(() {
    _month = DateTime(_month.year, _month.month + delta);
    _plans = _load();
  });

  void _refresh() => setState(() { _plans = _load(); });

  Future<void> _edit(Map<String, dynamic>? existing, DateTime selectedWeek) async {
    final member = _memberId;
    if (member == null) return;
    final week = _date(selectedWeek);
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => WeeklyServicePlanEditor(
        initialDays: existing == null ? null : List<String>.from(existing['days'] as List),
        initialTimes: existing == null ? null : List<String>.from(existing['times'] as List),
        title: widget.memberName ?? 'Üye',
        monthly: false,
        onSave: (days, times) async {
          if (existing == null) {
            await _db.from('weekly_service_plans').insert({
              'member_id': member, 'week_start': week, 'days': days, 'times': times,
            });
          } else {
            final row = await _db.from('weekly_service_plans').update({'days': days, 'times': times})
              .eq('id', existing['id']).select('id').maybeSingle();
            if (row == null) throw StateError('Plan güncellenemedi.');
          }
        },
      ),
    ));
    if (mounted && changed == true) _refresh();
  }

  Future<void> _assignMonth(List<DateTime> availableWeeks) async {
    final member = _memberId;
    if (member == null || availableWeeks.isEmpty) return;
    final month = _month;
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => WeeklyServicePlanEditor(
        title: '${widget.memberName ?? 'Üye'} · ${planMonthLabels[month.month-1]} ${month.year}',
        onSave: (days,times) async {
          final inserts = <Map<String,dynamic>>[];
          for(final week in availableWeeks) {
            final values = serviceMonthWeekValues(week, month, days, times);
            if(values['days']!.every((day)=>day.isEmpty)) continue;
            inserts.add({'member_id':member,'week_start':_date(week),...values});
          }
          if(inserts.isEmpty) throw StateError('Bu aya uygun gün bulunamadı.');
          // One atomic insert; existing weekly records are never overwritten.
          await _db.from('weekly_service_plans').insert(inserts);
        },
      ),
    ));
    if(mounted && changed==true) _refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.memberName == null ? 'Aylık programım' : 'Aylık program')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      if (widget.memberName != null) Text(widget.memberName!, style: Theme.of(context).textTheme.headlineSmall),
      Card(child: Row(children: [
        IconButton(tooltip: 'Önceki ay', onPressed: () => _changeMonth(-1), icon: const Icon(Icons.chevron_left)),
        Expanded(child: Text('${planMonthLabels[_month.month-1]} ${_month.year}',textAlign:TextAlign.center,style:Theme.of(context).textTheme.titleLarge)),
        IconButton(tooltip:'Sonraki ay',onPressed:()=>_changeMonth(1),icon:const Icon(Icons.chevron_right)),
      ])),
      const SizedBox(height: 16),
      FutureBuilder<List<Map<String,dynamic>>>(future:_plans,builder:(context,snapshot) {
        if(snapshot.connectionState!=ConnectionState.done)return const LinearProgressIndicator();
        if(snapshot.hasError)return Column(children:[
          const Text('Aylık program yüklenemedi.'),
          OutlinedButton(onPressed:_refresh,child:const Text('Tekrar dene')),
        ]);
        final plans=snapshot.data??[];
        final weeks=serviceMonthWeeks(_month);
        final uid=_db.auth.currentUser?.id;
        final ownWeeks=plans.where((row)=>row['created_by']==uid).map((r)=>r['week_start'].toString()).toSet();
        final available=weeks.where((week)=>!ownWeeks.contains(_date(week))).toList();
        return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          if(widget.canEdit && available.isNotEmpty) ...[
            FilledButton.icon(onPressed:()=>_assignMonth(available),icon:const Icon(Icons.calendar_month),label:const Text('Aylık program ata')),
            const Padding(padding:EdgeInsets.symmetric(vertical:8),child:Text('Seçilen günler bu ayın henüz programlanmamış haftalarına uygulanır. Mevcut programlar korunur.')),
          ],
          for(final week in weeks) ...[
            Padding(padding:const EdgeInsets.only(top:16,bottom:8),child:Text(_weekLabel(week),style:Theme.of(context).textTheme.titleMedium)),
            ..._weekCards(week,plans,uid),
          ],
        ]);
      }),
    ]),
  );

  String _weekLabel(DateTime week){
    final within=[for(var i=0;i<7;i++) if(serviceDayInMonth(week,i,_month)) DateTime(week.year,week.month,week.day+i)];
    return '${within.first.day}–${within.last.day} ${planMonthLabels[_month.month-1]}';
  }
  List<Widget> _weekCards(DateTime week,List<Map<String,dynamic>> plans,String? uid){
    final rows=plans.where((r)=>r['week_start']==_date(week)).toList();
    Map<String,dynamic>? own;
    for(final row in rows){if(row['created_by']==uid) own=row;}
    final visible=rows.where((r){
      final days=List<String>.from(r['days'] as List);
      return [for(var i=0;i<7;i++) if(serviceDayInMonth(week,i,_month)) days[i]].any((d)=>d.isNotEmpty);
    }).toList();
    return [
      if(visible.isEmpty) const Card(child:Padding(padding:EdgeInsets.all(12),child:Text('Bu tarihler için program atanmadı.'))),
      for(final row in visible) Padding(padding:const EdgeInsets.only(bottom:8),child:Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Text(_roleLabel(row['creator_role']),style:Theme.of(context).textTheme.titleMedium),
        const SizedBox(height:8),
        for(var i=0;i<7;i++) if(serviceDayInMonth(week,i,_month)) ...[
          Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Expanded(child:Text('${DateTime(week.year,week.month,week.day+i).day} · ${weekDayLabels[i]}')),
            Expanded(child:Text(_slotLabel(row,i),textAlign:TextAlign.end)),
          ]),
          const Divider(height:16),
        ],
      ])))),
      if(widget.canEdit) OutlinedButton.icon(onPressed:()=>_edit(own,week),icon:const Icon(Icons.edit_calendar_outlined),label:Text(own==null?'Bu tarihleri planla':'Bu haftayı düzenle')),
    ];
  }
  String _slotLabel(Map<String,dynamic> row,int i){
    final day=(row['days'] as List)[i].toString();
    final time=(row['times'] as List)[i].toString();
    return day.isEmpty?'Plan yok':'$day${time.isEmpty?'':' • $time'}';
  }
}

class WeeklyServicePlanEditor extends StatefulWidget {
  const WeeklyServicePlanEditor({
    super.key, required this.title, required this.onSave, this.initialDays, this.initialTimes, this.monthly = true,
  });
  final String title;
  final bool monthly;
  final Future<void> Function(List<String>, List<String>) onSave;
  final List<String>? initialDays;
  final List<String>? initialTimes;

  @override
  State<WeeklyServicePlanEditor> createState() => _WeeklyServicePlanEditorState();
}

class _WeeklyServicePlanEditorState extends State<WeeklyServicePlanEditor> {
  late final List<String> _days = List<String>.from(widget.initialDays ?? List.filled(7, ''));
  late final List<String> _times = List<String>.from(widget.initialTimes ?? List.filled(7, ''));
  bool _saving = false;
  String? _error;

  Future<void> _chooseTime(int index) async {
    final selected = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 9, minute: 0));
    if (!mounted || selected == null) return;
    setState(() => _times[index] = '${selected.hour.toString().padLeft(2, '0')}:${selected.minute.toString().padLeft(2, '0')}');
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_days.every((day) => day.isEmpty)) {
      setState(() => _error = 'En az bir gün için randevu seç.');
      return;
    }
    setState(() { _saving = true; _error = null; });
    try {
      await widget.onSave(List.of(_days), List.of(_times)).timeout(const Duration(seconds: 15));
      if (mounted && ModalRoute.of(context)?.isCurrent == true) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) setState(() { _error = 'Program kaydedilemedi. Yetkini ve bağlantını kontrol et.'; _saving = false; });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.monthly?'Aylık program ata':'Program günlerini düzenle')),
    body: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
      Text(widget.title, style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 8),
      Text(widget.monthly?'Günleri ve saatleri seç. Plan bu ayın boş haftalarına uygulanacak.':'Bu haftanın tamamını (diğer aya taşan günler dahil) düzenliyorsun.'),
      const SizedBox(height: 16),
      for (var index = 0; index < 7; index++) Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Card(child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(weekDayLabels[index], style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              key: ValueKey('weekday-$index'),
              initialValue: _days[index],
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Program'),
              items: serviceSlotLabels.map((slot) => DropdownMenuItem(value: slot, child: Text(slot.isEmpty ? 'Plan yok' : slot))).toList(),
              onChanged: _saving ? null : (value) => setState(() {
                _days[index] = value ?? '';
                if (_days[index].isEmpty) _times[index] = '';
              }),
            ),
            if (_days[index].isNotEmpty) TextButton.icon(
              onPressed: _saving ? null : () => _chooseTime(index),
              icon: const Icon(Icons.schedule),
              label: Text(_times[index].isEmpty ? 'Saat ekle' : _times[index]),
            ),
          ]),
        )),
      ),
      if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      FilledButton.icon(onPressed: _saving ? null : _save, icon: const Icon(Icons.check), label: Text(_saving ? 'Kaydediliyor…' : 'Programı kaydet')),
    ]),
  );
}
