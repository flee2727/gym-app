import 'dart:async';

import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class StaffAvailabilityScreen extends StatefulWidget {
  const StaffAvailabilityScreen({super.key, this.loadHours, this.now});

  final Future<List<Map<String, dynamic>>> Function()? loadHours;
  final DateTime Function()? now;

  @override
  State<StaffAvailabilityScreen> createState() =>
      _StaffAvailabilityScreenState();
}

class _StaffAvailabilityScreenState extends State<StaffAvailabilityScreen> {
  late Future<List<Map<String, dynamic>>> _future;
  Timer? _clock;

  DateTime get _salonTime => (widget.now?.call() ?? DateTime.now())
      .toUtc()
      .add(const Duration(hours: 3));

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
    _updateOnNextMinute();
  }

  void _updateOnNextMinute() {
    final time = _salonTime;
    final remaining = Duration(
      microseconds: Duration.microsecondsPerMinute -
          (time.second * Duration.microsecondsPerSecond +
              time.millisecond * Duration.microsecondsPerMillisecond +
              time.microsecond),
    );
    _clock = Timer(remaining, () {
      if (!mounted) return;
      setState(() {});
      _updateOnNextMinute();
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  void _load() {
    _future = widget.loadHours?.call() ??
        Supabase.instance.client
            .from('staff_availability')
            .select(
                'staff_id,weekday,starts_at,ends_at,active,public_note,profiles(full_name,role)')
            .eq('active', true)
            .order('weekday')
            .order('starts_at')
            .then((rows) => List<Map<String, dynamic>>.from(rows));
  }

  String _timeLabel(dynamic value) {
    final text = value?.toString() ?? '';
    return text.length >= 5 ? text.substring(0, 5) : text;
  }

  int? _minutes(String time) {
    if (time.length != 5 || time[2] != ':') return null;
    final hours = int.tryParse(time.substring(0, 2));
    final minutes = int.tryParse(time.substring(3));
    if (hours == null ||
        minutes == null ||
        hours < 0 ||
        hours > 24 ||
        minutes < 0 ||
        minutes > 59 ||
        (hours == 24 && minutes != 0)) return null;
    return hours * 60 + minutes;
  }

  @override
  Widget build(BuildContext context) {
    final now = _salonTime;
    final currentMinute = now.hour * 60 + now.minute;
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
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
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
              final startLabel = _timeLabel(row['starts_at']);
              final endLabel = _timeLabel(row['ends_at']);
              final start = _minutes(startLabel);
              final end = _minutes(endLabel);
              final hasHours = weekday >= 1 &&
                  weekday <= 7 &&
                  start != null &&
                  end != null &&
                  end > start;
              final withinHours = hasHours &&
                  now.weekday == weekday &&
                  currentMinute >= start &&
                  currentMinute < end;
              final status = !hasHours
                  ? 'Çalışma saati doğrulanamadı'
                  : withinHours
                      ? 'Çalışma saati içinde'
                      : 'Çalışma saati dışında';
              final timeRange = '$startLabel–$endLabel';

              return Card(
                child: ListTile(
                  leading: const CircleAvatar(
                      backgroundColor: AppTheme.accentSoft,
                      child:
                          Icon(Icons.fitness_center, color: AppTheme.accent)),
                  title: Text(profile['full_name']?.toString() ?? 'Eğitmen'),
                  subtitle: Text(
                    '$dayLabel • $timeRange${note.isEmpty ? '' : ' • $note'}\n$status',
                  ),
                  isThreeLine: true,
                ),
              );
            },
          );
        },
      ),
    );
  }
}
