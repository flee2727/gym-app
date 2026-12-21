import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _roles = {'pt': 'Antrenör', 'dietitian': 'Diyetisyen', 'reception': 'Resepsiyon'};
const _statuses = {'pending': 'Onay bekliyor', 'approved': 'Onaylandı', 'rejected': 'Reddedildi'};

class StaffApplicationScreen extends StatefulWidget {
  const StaffApplicationScreen({super.key, this.review = false});
  final bool review;
  @override
  State<StaffApplicationScreen> createState() => _StaffApplicationScreenState();
}

class _StaffApplicationScreenState extends State<StaffApplicationScreen> {
  final _db = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _applications;
  String _role = 'pt';
  bool _busy = false;

  @override
  void initState() { super.initState(); _refresh(); }

  void _refresh() { _applications = _load(); }

  Future<List<Map<String, dynamic>>> _load() async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return [];
    final query = _db.from('staff_applications').select('id,applicant_id,requested_role,status,created_at,applicant:profiles!staff_applications_applicant_id_fkey(full_name)');
    final rows = await (widget.review ? query : query.eq('applicant_id', uid))
        .order('created_at', ascending: false).limit(100).timeout(const Duration(seconds: 15));
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _db.from('staff_applications').insert({'requested_role': _role});
      if (mounted) { setState(_refresh); _message('Başvurun yöneticiye iletildi.'); }
    } catch (_) { if (mounted) _message('Başvuru kaydedilemedi. Bekleyen başvurunu kontrol et.'); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  void _message(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _review(Map<String, dynamic> row, bool accept) async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(accept ? 'Personel yetkisi verilsin mi?' : 'Başvuru reddedilsin mi?'),
      content: Text(accept ? 'Bu hesap onaylandığında ${_roles[row['requested_role']]} panelini kullanabilecek.' : 'Başvuru reddedilecek; hesap üye olarak kalacak.'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(accept ? 'Onayla' : 'Reddet'))],
    ));
    if (!mounted || confirmed != true || _busy) return;
    setState(() => _busy = true);
    try {
      final changed = await _db.from('staff_applications').update({'status': accept ? 'approved' : 'rejected'}).eq('id', row['id']).eq('status', 'pending').select('id').maybeSingle();
      if (changed == null) throw StateError('Application already reviewed');
      if (mounted) { setState(_refresh); _message(accept ? 'Personel yetkisi verildi.' : 'Başvuru reddedildi.'); }
    } catch (_) { if (mounted) _message('İşlem tamamlanamadı. Başvuruyu yenile.'); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.review ? 'Personel başvuruları' : 'Personel başvurusu'), actions: [IconButton(tooltip: 'Yenile', onPressed: _busy ? null : () => setState(_refresh), icon: const Icon(Icons.refresh))]),
    body: FutureBuilder<List<Map<String, dynamic>>>(future: _applications, builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
      if (snapshot.hasError) return Center(child: TextButton(onPressed: () => setState(_refresh), child: const Text('Başvuruları yeniden yükle')));
      final rows = snapshot.data ?? [];
      final pending = rows.any((r) => r['status'] == 'pending');
      return ListView(padding: const EdgeInsets.all(16), children: [
        if (!widget.review) ...[
          const Text('Personel olarak çalışmak için rolünü seç ve başvurunu gönder. Salon sahibi onaylamadan yetki verilmez.'),
          const SizedBox(height: 16),
          if (!pending) ...[
            DropdownButtonFormField<String>(value: _role, decoration: const InputDecoration(labelText: 'Başvurulacak görev'), items: _roles.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(), onChanged: _busy ? null : (v) => setState(() => _role = v ?? 'pt')),
            const SizedBox(height: 12),
            FilledButton(onPressed: _busy ? null : _submit, child: const Text('Başvuruyu gönder')),
          ],
          if (rows.any((r) => r['status'] == 'approved')) const Text('Onaylanan hesabınla çıkış yapıp yeniden giriş yaparak personel panelini açabilirsin.'),
          const SizedBox(height: 18),
        ],
        if (rows.isEmpty) const Text('Henüz başvuru bulunmuyor.'),
        for (final row in rows) Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.review ? ((row['applicant'] as Map?)?['full_name'] as String? ?? 'Başvuran') : (_roles[row['requested_role']] ?? 'Personel'), style: Theme.of(context).textTheme.titleMedium),
          Text('${_roles[row['requested_role']] ?? 'Personel'} • ${_statuses[row['status']] ?? 'Bilinmiyor'}'),
          if (widget.review && row['status'] == 'pending') Wrap(spacing: 8, children: [
            OutlinedButton(onPressed: _busy ? null : () => _review(row, false), child: const Text('Reddet')),
            FilledButton(onPressed: _busy ? null : () => _review(row, true), child: const Text('Onayla')),
          ]),
        ]))),
      ]);
    }),
  );
}
