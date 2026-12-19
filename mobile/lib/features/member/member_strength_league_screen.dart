import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';

/// Retains the H2H navigation destination but presents a private activity
/// journal, rather than comparing members' lifting loads or bodies.
class MemberStrengthLeagueScreen extends StatefulWidget {
  const MemberStrengthLeagueScreen({super.key});
  @override
  State<MemberStrengthLeagueScreen> createState() => _MemberStrengthLeagueScreenState();
}

class _MemberStrengthLeagueScreenState extends State<MemberStrengthLeagueScreen> {
  final _client = Supabase.instance.client;
  late DateTime _month;
  late Future<Map<DateTime, Set<String>>> _days;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    _month = DateTime(today.year, today.month);
    _days = _load();
  }

  Future<Map<DateTime, Set<String>>> _load() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return {};
    final start = _month;
    final end = DateTime(start.year, start.month + 1);
    final rows = await _client.from('workout_logs').select('performed_at,exercises(name)')
        .eq('member_id', uid).gte('performed_at', start.toUtc().toIso8601String())
        .lt('performed_at', end.toUtc().toIso8601String()).order('performed_at', ascending: false)
        .limit(1000).timeout(const Duration(seconds: 15));
    final grouped = <DateTime, Set<String>>{};
    for (final row in rows) {
      final date = DateTime.tryParse(row['performed_at'] as String? ?? '')?.toLocal();
      if (date == null) continue;
      final day = DateTime(date.year, date.month, date.day);
      (grouped[day] ??= {}).add((row['exercises'] as Map?)?['name'] as String? ?? 'Antrenman');
    }
    return grouped;
  }

  void _changeMonth(int amount) => setState(() {
    _month = DateTime(_month.year, _month.month + amount);
    _days = _load();
  });

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final thisMonth = DateTime(today.year, today.month);
    const months = ['Ocak','Şubat','Mart','Nisan','Mayıs','Haziran','Temmuz','Ağustos','Eylül','Ekim','Kasım','Aralık'];
    return Scaffold(
      appBar: AppBar(title: const Text('H2H Güç Ligi')),
      body: FutureBuilder<Map<DateTime, Set<String>>>(future: _days, builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: TextButton(onPressed: () => setState(() => _days = _load()), child: const Text('Tekrar dene')));
        final days = snapshot.data ?? {};
        final count = DateTime(_month.year, _month.month + 1, 0).day;
        final offset = _month.weekday - 1;
        return ListView(padding: const EdgeInsets.all(18), children: [
          Text('Antrenman günlüğüm', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 6),
          const Text('Kendi kayıtlarını keşfet. Dinlenme günleri de antrenmanın doğal bir parçasıdır.'),
          const SizedBox(height: 16),
          Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
            Row(children: [IconButton(tooltip: 'Önceki ay', onPressed: () => _changeMonth(-1), icon: const Icon(Icons.chevron_left)), Expanded(child: Text('${months[_month.month-1]} ${_month.year}', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium)), IconButton(tooltip: 'Sonraki ay', onPressed: _month.isBefore(thisMonth) ? () => _changeMonth(1) : null, icon: const Icon(Icons.chevron_right))]),
            Row(children: [for (final name in ['Pzt','Sal','Çar','Per','Cum','Cmt','Paz']) Expanded(child: Center(child: Text(name, style: Theme.of(context).textTheme.labelSmall)))]),
            const SizedBox(height: 8),
            GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, mainAxisSpacing: 4, crossAxisSpacing: 4), itemCount: offset + count, itemBuilder: (context, index) {
              if (index < offset) return const SizedBox.shrink();
              final day = DateTime(_month.year, _month.month, index - offset + 1);
              final recorded = days.containsKey(day);
              return Semantics(label: '${day.day}: ${recorded ? 'Kayıt var' : 'Kayıt yok'}', child: DecoratedBox(decoration: BoxDecoration(color: recorded ? AppTheme.lime.withValues(alpha: .18) : AppTheme.panelRaised, borderRadius: BorderRadius.circular(8)), child: Center(child: Text('${day.day}', style: TextStyle(color: recorded ? AppTheme.lime : null)))));
            }),
            const SizedBox(height: 10),
            const Text('Renkli günler: kayıt var', style: TextStyle(color: AppTheme.muted)),
          ]))),
          const SizedBox(height: 14),
          Text('Bu ayın kayıtları', style: Theme.of(context).textTheme.titleLarge),
          if (days.isEmpty) const Card(child: ListTile(title: Text('Bu ay henüz kayıt bulunmuyor.'))),
          for (final day in days.entries) Card(child: ListTile(leading: const Icon(Icons.event_note_outlined), title: Text('${day.key.day} ${months[day.key.month-1]}'), subtitle: Text(day.value.join(' • ')))),
        ]);
      }),
    );
  }
}
