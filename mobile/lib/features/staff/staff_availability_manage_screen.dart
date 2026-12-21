import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/mix4_ui.dart';
import '../../core/widgets/settled_dialog.dart';

class StaffAvailabilityManageScreen extends StatefulWidget {
  const StaffAvailabilityManageScreen({super.key});

  @override
  State<StaffAvailabilityManageScreen> createState() =>
      _StaffAvailabilityManageScreenState();
}

class _StaffAvailabilityManageScreenState
    extends State<StaffAvailabilityManageScreen> {
  final db = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _rows;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final userId = db.auth.currentUser?.id;
    if (userId == null) {
      _rows = Future.value([]);
      return;
    }
    _rows = db
        .from('staff_availability')
        .select('id,weekday,starts_at,ends_at,active,public_note')
        .eq('staff_id', userId)
        .order('weekday')
        .then((rows) => List<Map<String, dynamic>>.from(rows));
  }

  Future<void> _add() async {
    final note = TextEditingController();
    var day = 1;
    var start = const TimeOfDay(hour: 9, minute: 0);
    var end = const TimeOfDay(hour: 17, minute: 0);

    final ok = await showSettledDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, refresh) => AlertDialog(
          title: const Text('Çalışma saati ekle'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: day,
                items: const [
                  DropdownMenuItem(value: 1, child: Text('Pazartesi')),
                  DropdownMenuItem(value: 2, child: Text('Salı')),
                  DropdownMenuItem(value: 3, child: Text('Çarşamba')),
                  DropdownMenuItem(value: 4, child: Text('Perşembe')),
                  DropdownMenuItem(value: 5, child: Text('Cuma')),
                  DropdownMenuItem(value: 6, child: Text('Cumartesi')),
                  DropdownMenuItem(value: 7, child: Text('Pazar')),
                ],
                onChanged: (value) => refresh(() => day = value ?? 1),
              ),
              ListTile(
                title: Text('Başlangıç: ${start.format(dialogContext)}'),
                onTap: () async {
                  final selected = await showTimePicker(
                    context: dialogContext,
                    initialTime: start,
                  );
                  if (selected != null) {
                    refresh(() => start = selected);
                  }
                },
              ),
              ListTile(
                title: Text('Bitiş: ${end.format(dialogContext)}'),
                onTap: () async {
                  final selected = await showTimePicker(
                    context: dialogContext,
                    initialTime: end,
                  );
                  if (selected != null) {
                    refresh(() => end = selected);
                  }
                },
              ),
              TextField(
                controller: note,
                decoration: const InputDecoration(
                  labelText: 'Üyelere gösterilecek not (isteğe bağlı)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );

    if (ok == true &&
        end.hour * 60 + end.minute > start.hour * 60 + start.minute) {
      try {
        final userId = db.auth.currentUser?.id;
        if (userId == null) return;
        await db.from('staff_availability').insert({
          'staff_id': userId,
          'weekday': day,
          'starts_at':
              '${start.hour.toString().padLeft(2, '0')}:${start.minute.toString().padLeft(2, '0')}:00',
          'ends_at':
              '${end.hour.toString().padLeft(2, '0')}:${end.minute.toString().padLeft(2, '0')}:00',
          'public_note': note.text.trim(),
          'active': true,
        });
        if (mounted) setState(_load);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Saat eklenemedi. Aynı gün ve başlangıç saati zaten kayıtlı olabilir.',
              ),
            ),
          );
        }
      }
    }
    note.dispose();
  }

  Future<void> _toggle(String id, bool active) async {
    try {
      await db
          .from('staff_availability')
          .update({'active': !active})
          .eq('id', id);
      if (mounted) setState(_load);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Çalışma saati güncellenemedi.')),
        );
      }
    }
  }

  Future<void> _delete(String id) async {
    try {
      await db.from('staff_availability').delete().eq('id', id);
      if (mounted) setState(_load);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Çalışma saati silinemedi.')),
        );
      }
    }
  }

  static const days = [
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
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: mix4AppBar(
        title: 'Çalışma saatlerim',
        eyebrow: 'ÜYELERE AÇIK',
        icon: Icons.schedule_rounded,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const Text('Saat ekle'),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _rows,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Mix4EmptyState(icon: Icons.cloud_off_rounded, title: 'Çalışma saatleri yüklenemedi', message: 'Bağlantını kontrol edip yeniden dene.');
          }
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) {
            return const Mix4EmptyState(icon: Icons.schedule_rounded, title: 'Henüz saat yayınlamadın', message: 'Sağ alttaki butondan üyelere açık çalışma saati ekle.');
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 90),
            children: [
              Mix4PageHeader(
                eyebrow: 'PERSONEL · UYGUNLUK',
                title: 'Çalışma saatlerim',
                subtitle: 'Yalnızca yayınladığın saatler üyelere görünür.',
                trailing: Mix4Badge(label: '${rows.length} SAAT'),
              ),
              const SizedBox(height: 16),
              ...rows.map((row) {
              final weekday = row['weekday'] as int;
              final startsAt = row['starts_at'].toString();
              final endsAt = row['ends_at'].toString();
              final active = row['active'] == true;
              return Card(
                child: SwitchListTile(
                  value: active,
                  title: Text(days[weekday]),
                  subtitle: Text(
                    '${startsAt.substring(0, 5)}–${endsAt.substring(0, 5)} • ${row['public_note'] ?? ''}',
                  ),
                  onChanged: (_) => _toggle(row['id'] as String, active),
                  secondary: IconButton(
                    onPressed: () => _delete(row['id'] as String),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ),
              );
              }),
            ],
          );
        },
      ),
    );
  }
}
