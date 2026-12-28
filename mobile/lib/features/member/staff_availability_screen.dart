import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class StaffAvailabilityScreen extends StatefulWidget {
  const StaffAvailabilityScreen({super.key});

  @override
  State<StaffAvailabilityScreen> createState() => _StaffAvailabilityScreenState();
}

class _StaffAvailabilityScreenState extends State<StaffAvailabilityScreen> {
  late Future<List<Map<String, dynamic>>> _future;

  static const List<String> _days = [
    '',
    'Pazartesi',
    'Salı',
    'Çarşamba',
    'Perşembe',
    'Cuma',
    'Cumartesi',
    'Pazar',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = Supabase.instance.client
        .from('staff_availability')
        .select('staff_id,weekday,starts_at,ends_at,active,public_note,profiles(full_name,role)')
        .eq('active', true)
        .order('weekday')
        .order('starts_at')
        .then((rows) => List<Map<String, dynamic>>.from(rows));
  }

  String _timeLabel(dynamic value) {
    final text = value?.toString() ?? '';
    return text.length >= 5 ? text.substring(0, 5) : text;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Eğitmen çalışma saatleri'),
        actions: [
          IconButton(
            onPressed: () => setState(_load),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(
              child: Text('Çalışma saatleri yüklenemedi.'),
            );
          }

          final rows = snapshot.data ?? [];
          if (rows.isEmpty) {
            return const Center(
              child: Text('Henüz yayınlanmış eğitmen saati yok.'),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(18,16,18,28),
            itemCount: rows.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final row = rows[index];
              final profile = row['profiles'] as Map? ?? {};
              final weekday = (row['weekday'] as int?) ?? 0;
              final dayLabel = weekday >= 1 && weekday <= 7
                  ? _days[weekday]
                  : 'Gün belirtilmemiş';
              final note = row['public_note']?.toString().trim() ?? '';
              final timeRange =
                  '${_timeLabel(row['starts_at'])}–${_timeLabel(row['ends_at'])}';

              return Card(
                child: ListTile(
                  leading: const CircleAvatar(backgroundColor: AppTheme.accentSoft, child: Icon(Icons.fitness_center, color: AppTheme.accent)),
                  title: Text(profile['full_name']?.toString() ?? 'Eğitmen'),
                  subtitle: Text(
                    '$dayLabel • $timeRange${note.isEmpty ? '' : ' • $note'}',
                  ),
                  trailing: const Chip(label: Text('Aktif')),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
