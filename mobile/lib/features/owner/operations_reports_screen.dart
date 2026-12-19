import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';

class OperationsReportsScreen extends StatefulWidget {
  const OperationsReportsScreen({super.key});

  @override
  State<OperationsReportsScreen> createState() => _OperationsReportsScreenState();
}

class _OperationsReportsScreenState extends State<OperationsReportsScreen> {
  final _db = Supabase.instance.client;
  DateTime _day = DateTime.now();
  late Future<Map<String, dynamic>> _daily;
  late Future<List<Map<String, dynamic>>> _classes;
  late Future<List<Map<String, dynamic>>> _weekly;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _date(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  String _dateLabel(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}.${value.month.toString().padLeft(2, '0')}.${value.year}';

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is List && value.isNotEmpty) {
      return Map<String, dynamic>.from(value.first as Map);
    }
    if (value is Map) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  int _number(dynamic value) =>
      value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? 0;

  void _load() {
    _daily = _db.rpc(
      'get_reception_daily_report',
      params: {'report_day': _date(_day)},
    ).then(_asMap);
    _classes = _db.rpc(
      'get_group_attendance_report',
      params: {'from_day': _date(_day), 'to_day': _date(_day)},
    ).then((value) => List<Map<String, dynamic>>.from(value as List));
    _weekly = _loadWeekly();
  }

  Future<List<Map<String, dynamic>>> _loadWeekly() async {
    final today = DateTime.now();
    final days = List.generate(
      7,
      (index) => DateTime(today.year, today.month, today.day - 6 + index),
    );
    final reports = await Future.wait(days.map((value) => _db.rpc(
      'get_reception_daily_report',
      params: {'report_day': _date(value)},
    )));
    return List.generate(days.length, (index) {
      final report = _asMap(reports[index]);
      return {'day': days[index], 'count': _number(report['checkins_count'])};
    });
  }

  Future<void> _refresh() async {
    setState(_load);
    await Future.wait<Object?>([_daily, _classes, _weekly]);
  }

  Future<void> _pickDay() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _day = selected;
      _load();
    });
  }

  Widget _metric({
    required String label,
    required dynamic value,
    required IconData icon,
    required String hint,
  }) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppTheme.panel,
      borderRadius: BorderRadius.circular(19),
      border: Border.all(color: AppTheme.surfaceBorder),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppTheme.lime.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, color: AppTheme.lime, size: 19),
        ),
        const Spacer(),
        Text('${_number(value)}',
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
      ]),
      const SizedBox(height: 12),
      Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
      const SizedBox(height: 3),
      Text(hint, style: const TextStyle(color: AppTheme.muted, fontSize: 10)),
    ]),
  );

  Widget _section(String title, String subtitle) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
      const SizedBox(height: 4),
      Text(subtitle, style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
    ]),
  );

  Widget _error(String message) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppTheme.panel,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppTheme.surfaceBorder),
    ),
    child: Row(children: [
      const Icon(Icons.cloud_off_outlined, color: AppTheme.muted),
      const SizedBox(width: 10),
      Expanded(child: Text(message, style: const TextStyle(color: AppTheme.muted))),
      IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)),
    ]),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('GÜNLÜK FAALİYETLER'),
      actions: [
        IconButton(tooltip: 'Tarih seç', onPressed: _pickDay,
          icon: const Icon(Icons.calendar_month_outlined)),
        IconButton(tooltip: 'Yenile', onPressed: _refresh,
          icon: const Icon(Icons.refresh)),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF292929), AppTheme.navy],
              ),
              borderRadius: BorderRadius.circular(23),
              border: Border.all(color: AppTheme.lime.withValues(alpha: .22)),
            ),
            child: Row(children: [
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('SALON YÖNETİMİ',
                    style: TextStyle(color: AppTheme.lime, fontSize: 10,
                      fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                  const SizedBox(height: 8),
                  const Text('Günün özeti',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 5),
                  Text(_dateLabel(_day),
                    style: const TextStyle(color: AppTheme.muted)),
                ],
              )),
              IconButton.filledTonal(
                tooltip: 'Başka gün seç',
                onPressed: _pickDay,
                icon: const Icon(Icons.edit_calendar_outlined),
              ),
            ]),
          ),
          const SizedBox(height: 24),
          _section('Katılım özeti', 'Seçilen günün giriş ve çıkış hareketleri'),
          FutureBuilder<Map<String, dynamic>>(
            future: _daily,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 26),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) return _error('Günlük rapor alınamadı.');
              final report = snapshot.data ?? {};
              return LayoutBuilder(builder: (context, constraints) {
                final width = (constraints.maxWidth - 12) / 2;
                return Wrap(spacing: 12, runSpacing: 12, children: [
                  SizedBox(width: width, child: _metric(
                    label: 'Toplam giriş', value: report['checkins_count'],
                    icon: Icons.login_rounded, hint: 'Gün içindeki girişler')),
                  SizedBox(width: width, child: _metric(
                    label: 'Toplam çıkış', value: report['checkouts_count'],
                    icon: Icons.logout_rounded, hint: 'Kaydedilen çıkışlar')),
                  SizedBox(width: width, child: _metric(
                    label: 'Tekil üye', value: report['unique_members'],
                    icon: Icons.people_alt_outlined, hint: 'Farklı üyeler')),
                  SizedBox(width: width, child: _metric(
                    label: 'Şu an içeride', value: report['currently_inside'],
                    icon: Icons.groups_2_outlined, hint: 'Açık giriş kayıtları')),
                ]);
              });
            },
          ),
          const SizedBox(height: 26),
          _section('Son 7 gün', 'Günlük giriş yoğunluğunu karşılaştır'),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _weekly,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              if (snapshot.hasError) return _error('Haftalık katılım verileri alınamadı.');
              final rows = snapshot.data ?? [];
              final total = rows.fold<int>(0, (sum, row) => sum + _number(row['count']));
              final maximum = rows.fold<int>(0,
                (max, row) => max > _number(row['count']) ? max : _number(row['count']));
              return Container(
                padding: const EdgeInsets.all(17),
                decoration: BoxDecoration(
                  color: AppTheme.panel,
                  borderRadius: BorderRadius.circular(19),
                  border: Border.all(color: AppTheme.surfaceBorder),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$total toplam giriş',
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 14),
                  ...rows.map((row) {
                    final day = row['day'] as DateTime;
                    final count = _number(row['count']);
                    const names = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(children: [
                        SizedBox(width: 76, child: Text(
                          '${names[day.weekday - 1]} ${day.day.toString().padLeft(2, '0')}.${day.month.toString().padLeft(2, '0')}',
                          style: const TextStyle(fontSize: 11, color: AppTheme.muted))),
                        Expanded(child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: maximum == 0 ? 0 : count / maximum,
                            minHeight: 9,
                            backgroundColor: AppTheme.surfaceBorder,
                          ),
                        )),
                        const SizedBox(width: 10),
                        SizedBox(width: 25, child: Text('$count',
                          textAlign: TextAlign.end,
                          style: const TextStyle(fontWeight: FontWeight.w800))),
                      ]),
                    );
                  }),
                ]),
              );
            },
          ),
          const SizedBox(height: 26),
          _section('Grup dersleri', 'Seçilen tarihteki katılım durumu'),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _classes,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              if (snapshot.hasError) return _error('Grup dersi raporu alınamadı.');
              final rows = snapshot.data ?? [];
              if (rows.isEmpty) {
                return Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppTheme.panel,
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: AppTheme.surfaceBorder),
                  ),
                  child: const Row(children: [
                    Icon(Icons.event_busy_outlined, color: AppTheme.muted),
                    SizedBox(width: 10),
                    Expanded(child: Text('Bu tarihte planlanmış grup dersi yok.',
                      style: TextStyle(color: AppTheme.muted))),
                  ]),
                );
              }
              return Column(children: rows.map((row) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: AppTheme.panel,
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: AppTheme.surfaceBorder),
                ),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0x2222CC88),
                    child: Icon(Icons.fitness_center, color: AppTheme.lime)),
                  title: Text(row['class_title']?.toString() ?? 'Grup dersi',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text(
                    '${row['starts_at']}\nKontenjan: ${row['capacity']}  •  Kayıt: ${row['booked_count']}\nKatıldı: ${row['attended_count']}  •  Gelmedi: ${row['no_show_count']}  •  İptal: ${row['cancelled_count']}',
                    style: const TextStyle(color: AppTheme.muted, height: 1.5)),
                  isThreeLine: true,
                ),
              )).toList());
            },
          ),
        ],
      ),
    ),
  );
}
