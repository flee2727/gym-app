import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/mix4_ui.dart';
import '../../core/widgets/settled_dialog.dart';

class GroupClassesScreen extends StatefulWidget {
  const GroupClassesScreen({super.key});
  @override State<GroupClassesScreen> createState() => _GroupClassesScreenState();
}
class _GroupClassesScreenState extends State<GroupClassesScreen> {
  final _db = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _future;
  bool _saving = false;
  @override void initState() { super.initState(); _load(); }
  void _load() {
    _future = _db.from('group_classes')
      .select('id,title,description,starts_at,ends_at,capacity,active')
      .order('starts_at', ascending: false).limit(150)
      .then((rows) => List<Map<String, dynamic>>.from(rows));
  }
  String _date(DateTime value) => '${value.day.toString().padLeft(2,'0')}.${value.month.toString().padLeft(2,'0')}.${value.year} ${value.hour.toString().padLeft(2,'0')}:${value.minute.toString().padLeft(2,'0')}';
  Future<void> _edit([Map<String, dynamic>? item]) async {
    final title = TextEditingController(text: item?['title'] as String? ?? '');
    final description = TextEditingController(text: item?['description'] as String? ?? '');
    final capacity = TextEditingController(text: (item?['capacity'] ?? 20).toString());
    var starts = DateTime.tryParse(item?['starts_at']?.toString() ?? '')?.toLocal() ?? DateTime.now().add(const Duration(days: 1));
    var ends = DateTime.tryParse(item?['ends_at']?.toString() ?? '')?.toLocal() ?? starts.add(const Duration(hours: 1));
    final result = await showSettledDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
      title: Text(item == null ? 'Yeni grup dersi' : 'Grup dersini düzenle'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: title, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Ders adı')),
        TextField(controller: description, maxLines: 3, decoration: const InputDecoration(labelText: 'Açıklama')),
        TextField(controller: capacity, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Kontenjan')),
        ListTile(contentPadding: EdgeInsets.zero, title: const Text('Başlangıç'), subtitle: Text(_date(starts)), onTap: () async {
          final d = await showDatePicker(context: ctx, firstDate: DateTime.now().subtract(const Duration(days: 365)), lastDate: DateTime.now().add(const Duration(days: 730)), initialDate: starts);
          if (d == null || !ctx.mounted) return;
          final t = await showTimePicker(context: ctx, initialTime: TimeOfDay.fromDateTime(starts));
          if (t != null) setDialog(() { starts = DateTime(d.year,d.month,d.day,t.hour,t.minute); if (!ends.isAfter(starts)) ends = starts.add(const Duration(hours: 1)); });
        }),
        ListTile(contentPadding: EdgeInsets.zero, title: const Text('Bitiş'), subtitle: Text(_date(ends)), onTap: () async {
          final d = await showDatePicker(context: ctx, firstDate: starts, lastDate: starts.add(const Duration(days: 2)), initialDate: ends.isBefore(starts) ? starts : ends);
          if (d == null || !ctx.mounted) return;
          final t = await showTimePicker(context: ctx, initialTime: TimeOfDay.fromDateTime(ends));
          if (t != null) setDialog(() => ends = DateTime(d.year,d.month,d.day,t.hour,t.minute));
        }),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx,false), child: const Text('Vazgeç')), FilledButton(onPressed: () => Navigator.pop(ctx,true), child: const Text('Kaydet'))],
    )));
    if (result == true) {
      final seats = int.tryParse(capacity.text);
      if (title.text.trim().isEmpty || seats == null || seats < 1 || seats > 500 || !ends.isAfter(starts)) {
        _message('Ders adı, 1–500 kontenjan ve geçerli saat aralığı girin.');
      } else {
        setState(() => _saving = true);
        try {
          final values = {'title': title.text.trim(), 'description': description.text.trim(), 'capacity': seats, 'starts_at': starts.toUtc().toIso8601String(), 'ends_at': ends.toUtc().toIso8601String()};
          if (item == null) { await _db.from('group_classes').insert({...values, 'active': true}); }
          else { await _db.from('group_classes').update(values).eq('id', item['id']); }
          if (mounted) { setState(_load); _message(item == null ? 'Grup dersi eklendi.' : 'Grup dersi güncellendi.'); }
        } catch (_) { if (mounted) _message('Kayıt yapılamadı. Yetki ve veritabanı durumunu kontrol edin.'); }
        finally { if (mounted) setState(() => _saving = false); }
      }
    }
    title.dispose(); description.dispose(); capacity.dispose();
  }
  Future<void> _toggle(Map<String,dynamic> item) async {
    final active = item['active'] == true;
    setState(() => _saving = true);
    try {
      await _db.from('group_classes').update({'active': !active}).eq('id', item['id']);
      if (mounted) setState(_load);
    } catch (_) { if (mounted) _message('Ders durumu değiştirilemedi.'); }
    finally { if (mounted) setState(() => _saving = false); }
  }
  void _message(String value) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value))); }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: mix4AppBar(
      title: 'Grup dersleri',
      eyebrow: 'SALON SAHİBİ',
      icon: Icons.event_rounded,
      actions: [IconButton(onPressed: _saving ? null : () => setState(_load), icon: const Icon(Icons.refresh_rounded))],
    ),
    floatingActionButton: FloatingActionButton.extended(onPressed: _saving ? null : () => _edit(), icon: const Icon(Icons.add_rounded), label: const Text('Yeni ders')),
    body: FutureBuilder<List<Map<String,dynamic>>>(future: _future, builder: (context,snapshot) {
      if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
      if (snapshot.hasError) return const Mix4EmptyState(icon: Icons.cloud_off_rounded, title: 'Dersler yüklenemedi', message: 'Bağlantını kontrol edip yeniden dene.');
      final rows = snapshot.data ?? [];
      if (rows.isEmpty) return const Mix4EmptyState(icon: Icons.event_rounded, title: 'Henüz ders yok', message: 'Sağ alttaki butondan ilk grup dersini oluştur.');
      return ListView.separated(padding: const EdgeInsets.fromLTRB(18,12,18,88), itemCount: rows.length + 1, separatorBuilder: (_,__) => const SizedBox(height: 8), itemBuilder: (context,index) {
        if (index == 0) return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Mix4PageHeader(
            eyebrow: 'SALON SAHİBİ · DERSLER',
            title: 'Grup dersleri',
            subtitle: 'Ders oluştur, kontenjanı yönet ve yayın durumunu değiştir.',
            trailing: Mix4Badge(label: '${rows.length} DERS'),
          ),
        );
        final row = rows[index - 1];
        return Card(child: ListTile(
          leading: Mix4IconBadge(icon: row['active'] == true ? Icons.groups_rounded : Icons.event_busy_rounded),
          title: Text(row['title'] as String? ?? 'Grup dersi'),
          subtitle: Text('${_date(DateTime.tryParse(row['starts_at']?.toString() ?? '')?.toLocal() ?? DateTime.now())} • ${row['capacity']} kişi • ${row['active'] == true ? 'Yayında' : 'Pasif'}${(row['description'] as String?)?.isNotEmpty == true ? '\n${row['description']}' : ''}'),
          isThreeLine: true,
          trailing: PopupMenuButton<String>(enabled: !_saving, onSelected: (value) { if (value == 'edit') _edit(row); if (value == 'toggle') _toggle(row); }, itemBuilder: (_) => [
            const PopupMenuItem(value: 'edit', child: Text('Düzenle')),
            PopupMenuItem(value: 'toggle', child: Text(row['active'] == true ? 'Yayından kaldır' : 'Yeniden yayınla')),
          ]),
        ));
      });
    }),
  );
}
