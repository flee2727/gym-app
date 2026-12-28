import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/mix4_ui.dart';

class PtAppointmentsScreen extends StatefulWidget {
  const PtAppointmentsScreen({super.key, this.ownerView = false});
  final bool ownerView;
  @override
  State<PtAppointmentsScreen> createState() => _PtAppointmentsScreenState();
}
class _PtAppointmentsScreenState extends State<PtAppointmentsScreen> {
  late Future<List<Map<String, dynamic>>> _appointments;
  bool _busy = false;
  @override
  void initState() { super.initState(); _load(); }
  void _load() {
    final client = Supabase.instance.client;
    final query = client.from('pt_appointments')
      .select('id,starts_at,ends_at,status,member_note,profiles!pt_appointments_member_id_fkey(full_name,phone)');
    _appointments = (widget.ownerView ? query : query.eq('pt_id', client.auth.currentUser!.id))
      .order('starts_at')
      .then((rows) => List<Map<String, dynamic>>.from(rows));
  }
  String _date(String value) {
    final d = DateTime.tryParse(value)?.toLocal();
    if (d == null) return value;
    return '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year} • ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }
  Future<void> _setStatus(String id, String status) async {
    setState(() => _busy = true);
    try {
      await Supabase.instance.client.from('pt_appointments').update({'status': status}).eq('id', id);
      if (mounted) setState(_load);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Randevu güncellenemedi.')));
    } finally { if (mounted) setState(() => _busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: mix4AppBar(
      title: 'PT randevuları',
      eyebrow: 'BİREBİR SEANS',
      icon: Icons.event_available_rounded,
      actions: [IconButton(onPressed: () => setState(_load), icon: const Icon(Icons.refresh_rounded))],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _appointments,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return const Mix4EmptyState(icon: Icons.cloud_off_rounded, title: 'Randevular yüklenemedi', message: 'Bağlantını kontrol edip yeniden dene.');
        final rows = snapshot.data ?? [];
        if (rows.isEmpty) return const Mix4EmptyState(icon: Icons.event_available_rounded, title: 'Henüz randevu yok', message: 'Üyelerden gelen birebir PT talepleri burada görünecek.');
        return ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 28), children: [
          Mix4PageHeader(
            eyebrow: 'PT PANELİ',
            title: 'Randevular',
            subtitle: 'Talepleri onayla, reddet veya tamamlandı olarak işaretle.',
            trailing: Mix4Badge(label: '${rows.length} TALEP'),
          ),
          const SizedBox(height: 18),
          ...rows.map((row) {
          final member = row['profiles'] as Map? ?? {};
          final status = row['status'] as String? ?? 'pending';
          return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(member['full_name'] as String? ?? 'Danışan', style: Theme.of(context).textTheme.titleMedium),
            Text('${_date(row['starts_at'] as String)} – ${_date(row['ends_at'] as String)}'),
            if ((row['member_note'] as String? ?? '').isNotEmpty) Text('Not: ${row['member_note']}'),
            const SizedBox(height: 8),
            Row(children: [
              Chip(backgroundColor:AppTheme.accentSoft,label: Text({'pending':'Onay bekliyor','confirmed':'Onaylandı','cancelled':'İptal edildi','completed':'Tamamlandı'}[status] ?? status)),
              const Spacer(),
              if (status == 'pending') ...[
                TextButton(onPressed: _busy ? null : () => _setStatus(row['id'] as String, 'cancelled'), child: const Text('Reddet')),
                FilledButton(onPressed: _busy ? null : () => _setStatus(row['id'] as String, 'confirmed'), child: const Text('Onayla')),
              ],
              if (status == 'confirmed') FilledButton.tonal(onPressed: _busy ? null : () => _setStatus(row['id'] as String, 'completed'), child: const Text('Tamamlandı')),
            ]),
          ])));
        }),
        ]);
      },
    ),
  );
}
