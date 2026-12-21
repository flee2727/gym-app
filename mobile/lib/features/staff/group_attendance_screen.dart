import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/mix4_ui.dart';

class GroupAttendanceScreen extends StatefulWidget {
  const GroupAttendanceScreen({super.key});
  @override State<GroupAttendanceScreen> createState() => _GroupAttendanceScreenState();
}
class _GroupAttendanceScreenState extends State<GroupAttendanceScreen> {
  final _client = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _classes;
  bool _busy = false;
  @override void initState() { super.initState(); _load(); }
  void _load() {
    _classes = _client.from('group_classes')
      .select('id,title,starts_at,capacity,instructor_id,profiles!group_classes_instructor_id_fkey(full_name),class_bookings(id,status,member_id,profiles!class_bookings_member_id_fkey(full_name,phone))')
      .order('starts_at', ascending: false).limit(60)
      .then((rows) => List<Map<String, dynamic>>.from(rows));
  }
  String _stamp(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return 'Tarih yok';
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
  Future<void> _mark(String bookingId, String status) async {
    setState(() => _busy = true);
    try {
      await _client.rpc('mark_group_class_attendance', params: {'target_booking': bookingId, 'attendance_status': status});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(status == 'attended' ? 'Katılım kaydedildi.' : 'Katılmadı olarak işaretlendi.')));
        setState(_load);
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Katılım güncellenemedi. Yetkiyi ve Stage 8 migration durumunu kontrol edin.')));
    } finally { if (mounted) setState(() => _busy = false); }
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: mix4AppBar(
      title: 'Katılım takibi',
      eyebrow: 'GRUP DERSLERİ',
      icon: Icons.fact_check_rounded,
      actions: [IconButton(onPressed: _busy ? null : () => setState(_load), icon: const Icon(Icons.refresh_rounded))],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(future: _classes, builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
      if (snapshot.hasError) return const Mix4EmptyState(icon: Icons.cloud_off_rounded, title: 'Dersler yüklenemedi', message: 'Bağlantını kontrol edip yeniden dene.');
      final classes = snapshot.data ?? [];
      if (classes.isEmpty) return const Mix4EmptyState(icon: Icons.groups_outlined, title: 'Henüz ders yok', message: 'Planlanmış bir grup dersi bulunmuyor.');
      return ListView.builder(padding: const EdgeInsets.fromLTRB(18, 12, 18, 28), itemCount: classes.length + 1, itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Mix4PageHeader(
              eyebrow: 'RESEPSİYON · GRUP DERSİ',
              title: 'Katılım takibi',
              subtitle: 'Rezervasyonları katıldı veya katılmadı olarak işaretle.',
              trailing: Mix4Badge(label: '${classes.length} DERS'),
            ),
          );
        }
        final item = classes[index - 1];
        final bookings = List<Map<String, dynamic>>.from(item['class_bookings'] as List? ?? []);
        final pending = bookings.where((b) => b['status'] == 'booked').length;
        final attended = bookings.where((b) => b['status'] == 'attended').length;
        final noShow = bookings.where((b) => b['status'] == 'no_show').length;
        final instructor = item['profiles'] as Map? ?? {};
        return Card(margin: const EdgeInsets.only(bottom: 14), child: ExpansionTile(
          leading: const CircleAvatar(child: Icon(Icons.groups)),
          title: Text(item['title'] as String? ?? 'Grup dersi'),
          subtitle: Text('${_stamp(item['starts_at'])} • ${instructor['full_name'] ?? 'Eğitmen atanmadı'}\n${bookings.length}/${item['capacity']} rezervasyon'),
          children: [
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Wrap(spacing: 8, children: [
              Chip(label: Text('Bekleyen: $pending')), Chip(label: Text('Katıldı: $attended')), Chip(label: Text('Katılmadı: $noShow')),
            ])),
            if (bookings.isEmpty) const ListTile(title: Text('Henüz rezervasyon yok.')),
            ...bookings.map((booking) {
              final member = booking['profiles'] as Map? ?? {};
              final status = booking['status'] as String? ?? '';
              final terminal = status != 'booked';
              return ListTile(
                leading: Icon(status == 'attended' ? Icons.check_circle : status == 'no_show' ? Icons.person_off : Icons.person_outline),
                title: Text(member['full_name'] as String? ?? 'Üye'),
                subtitle: Text('${member['phone'] ?? ''} • ${status == 'attended' ? 'Katıldı' : status == 'no_show' ? 'Katılmadı' : status == 'cancelled' ? 'İptal edildi' : 'Rezervasyonlu'}'),
                trailing: terminal ? null : PopupMenuButton<String>(enabled: !_busy, onSelected: (value) => _mark(booking['id'] as String, value), itemBuilder: (_) => const [
                  PopupMenuItem(value: 'attended', child: Text('Katıldı')),
                  PopupMenuItem(value: 'no_show', child: Text('Katılmadı')),
                ]),
              );
            }),
          ],
        ));
      });
    }),
  );
}
