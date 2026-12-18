import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const weekDayLabels = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];
const serviceSlotLabels = ['', 'PT görüşmesi', 'Salon randevusu', 'Diyetisyen görüşmesi', 'Takip görüşmesi'];

DateTime mondayOf(DateTime date) => DateTime(date.year, date.month, date.day - date.weekday + 1);
String _date(DateTime date) => date.toIso8601String().substring(0, 10);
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
  late DateTime _week;
  late Future<List<Map<String, dynamic>>> _plans;
  String? get _memberId => widget.memberId ?? _db.auth.currentUser?.id;

  @override
  void initState() {
    super.initState();
    _week = mondayOf(DateTime.now());
    _plans = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final member = _memberId;
    if (member == null) throw StateError('Oturum gerekli');
    return List<Map<String, dynamic>>.from(await _db.from('weekly_service_plans')
      .select('id,created_by,creator_role,days,times')
      .eq('member_id', member).eq('week_start', _date(_week))
      .order('created_at').timeout(const Duration(seconds: 15)));
  }

  void _changeWeek(int delta) => setState(() {
    _week = DateTime(_week.year, _week.month, _week.day + delta * 7);
    _plans = _load();
  });

  void _refresh() => setState(() { _plans = _load(); });

  Future<void> _edit(Map<String, dynamic>? existing) async {
    final member = _memberId;
    if (member == null) return;
    final week = _date(_week);
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => WeeklyServicePlanEditor(
        initialDays: existing == null ? null : List<String>.from(existing['days'] as List),
        initialTimes: existing == null ? null : List<String>.from(existing['times'] as List),
        title: widget.memberName ?? 'Üye',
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

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.memberName == null ? 'Haftalık programım' : 'Haftalık program')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      if (widget.memberName != null) Text(widget.memberName!, style: Theme.of(context).textTheme.headlineSmall),
      Card(child: Row(children: [
        IconButton(tooltip: 'Önceki hafta', onPressed: () => _changeWeek(-1), icon: const Icon(Icons.chevron_left)),
        Expanded(child: Text('${_date(_week)} – ${_date(DateTime(_week.year, _week.month, _week.day + 6))}',
          textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleSmall)),
        IconButton(tooltip: 'Sonraki hafta', onPressed: () => _changeWeek(1), icon: const Icon(Icons.chevron_right)),
      ])),
      const SizedBox(height: 16),
      FutureBuilder<List<Map<String, dynamic>>>(future: _plans, builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const LinearProgressIndicator();
        if (snapshot.hasError) return Column(children: [
          const Text('Haftalık program yüklenemedi.'),
          OutlinedButton(onPressed: _refresh, child: const Text('Tekrar dene')),
        ]);
        final plans = snapshot.data ?? [];
        Map<String, dynamic>? own;
        for (final row in plans) {
          if (row['created_by'] == _db.auth.currentUser?.id) own = row;
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (widget.canEdit) FilledButton.icon(
            onPressed: () => _edit(own),
            icon: const Icon(Icons.edit_calendar_outlined),
            label: Text(own == null ? 'Haftalık program ata' : 'Programımı düzenle'),
          ),
          if (plans.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Bu hafta için henüz program atanmadı.')),
          ...plans.map((row) {
            final days = List<String>.from(row['days'] as List);
            final times = List<String>.from(row['times'] as List);
            return Padding(padding: const EdgeInsets.only(top: 12), child: Card(child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(_roleLabel(row['creator_role']), style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                for (var index = 0; index < 7; index++) ...[
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: Text(weekDayLabels[index])),
                    Expanded(child: Text(days[index].isEmpty ? 'Plan yok' : '${days[index]}${times[index].isEmpty ? '' : ' • ${times[index]}'}', textAlign: TextAlign.end)),
                  ]),
                  if (index != 6) const Divider(height: 19),
                ],
              ]),
            )));
          }),
        ]);
      }),
    ]),
  );
}

class WeeklyServicePlanEditor extends StatefulWidget {
  const WeeklyServicePlanEditor({
    super.key, required this.title, required this.onSave, this.initialDays, this.initialTimes,
  });
  final String title;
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
    appBar: AppBar(title: const Text('Haftalık program ata')),
    body: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
      Text(widget.title, style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 8),
      const Text('Günlük görüşme veya salon randevusunu seç. Gerekirse saat ekle.'),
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
