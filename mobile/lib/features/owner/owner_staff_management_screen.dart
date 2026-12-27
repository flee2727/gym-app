import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/mix4_ui.dart';

class OwnerStaffManagementScreen extends StatefulWidget {
  const OwnerStaffManagementScreen({super.key});
  @override
  State<OwnerStaffManagementScreen> createState() => _OwnerStaffManagementScreenState();
}

class _OwnerStaffManagementScreenState extends State<OwnerStaffManagementScreen> {
  final _client = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _staff;
  late Future<List<Map<String, dynamic>>> _members;
  late Future<List<Map<String, dynamic>>> _assignments;
  bool _busy = false;

  @override
  void initState() { super.initState(); _refresh(); }

  void _refresh() {
    _staff = _loadStaff();
    _members = _client.from('profiles').select('id,full_name,phone')
      .eq('role', 'member').order('full_name')
      .then((r) => List<Map<String, dynamic>>.from(r));
    _assignments = _client.from('pt_assignments')
      .select('id,staff_id,member_id,staff_role,active,staff:profiles!pt_assignments_staff_id_fkey(full_name),member:profiles!pt_assignments_member_id_fkey(full_name)')
      .order('created_at', ascending: false)
      .then((r) => List<Map<String, dynamic>>.from(r));
  }

  Future<List<Map<String, dynamic>>> _loadStaff() async {
    final staff = await _client.from('profiles').select('id,full_name,phone,role')
        .inFilter('role', ['pt', 'dietitian']).order('full_name');
    final trainers = staff.where((row) => row['role'] == 'pt').map((row) => row['id']).toList();
    if (trainers.isEmpty) return staff;
    final privatePhones = await _client.rpc('read_private_pt_phones', params: {
      'profile_ids': trainers,
    });
    final phonesById = {
      for (final row in privatePhones as List)
        row['profile_id']: row['phone'],
    };
    return [
      for (final row in staff)
        {...row, if (phonesById.containsKey(row['id'])) 'phone': phonesById[row['id']]},
    ];
  }

  Future<void> _createAssignment() async {
    final staff = await _staff;
    final members = await _members;
    if (!mounted) return;
    if (staff.isEmpty || members.isEmpty) {
      _message('Atama için en az bir PT/diyetisyen ve bir üye hesabı gerekli.');
      return;
    }
    String? staffId = staff.first['id'] as String;
    String? memberId = members.first['id'] as String;
    String role = staff.first['role'] as String;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
        title: const Text('Danışan-personel eşleştir'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            value: role,
            decoration: const InputDecoration(labelText: 'Uzmanlık'),
            items: const [
              DropdownMenuItem(value: 'pt', child: Text('Personal Trainer')),
              DropdownMenuItem(value: 'dietitian', child: Text('Diyetisyen')),
            ],
            onChanged: (v) => refresh(() {
              role = v ?? 'pt';
              final matching = staff.where((s) => s['role'] == role).toList();
              staffId = matching.isEmpty ? null : matching.first['id'] as String;
            }),
          ),
          DropdownButtonFormField<String>(
            value: staffId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Personel'),
            items: staff.where((s) => s['role'] == role).map((s) => DropdownMenuItem(
              value: s['id'] as String,
              child: Text(s['full_name'] as String? ?? 'Personel', overflow: TextOverflow.ellipsis),
            )).toList(),
            onChanged: (v) => refresh(() => staffId = v),
          ),
          DropdownButtonFormField<String>(
            value: memberId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Üye'),
            items: members.map((m) => DropdownMenuItem(
              value: m['id'] as String,
              child: Text(m['full_name'] as String? ?? 'Üye', overflow: TextOverflow.ellipsis),
            )).toList(),
            onChanged: (v) => refresh(() => memberId = v),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Atamayı kaydet')),
        ],
      )),
    );
    if (ok != true || staffId == null || memberId == null) return;
    setState(() => _busy = true);
    try {
      await _client.from('pt_assignments').upsert({
        'staff_id': staffId,
        'member_id': memberId,
        'staff_role': role,
        'active': true,
      }, onConflict: 'staff_id,member_id,staff_role');
      if (mounted) { _message('Danışan ataması kaydedildi.'); setState(_refresh); }
    } catch (_) {
      if (mounted) _message('Atama kaydedilemedi. Rol ve veritabanı izinlerini kontrol edin.');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _setActive(String id, bool active) async {
    setState(() => _busy = true);
    try {
      await _client.from('pt_assignments').update({'active': active}).eq('id', id);
      if (mounted) setState(_refresh);
    } catch (_) {
      if (mounted) _message('Atama durumu değiştirilemedi.');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: mix4AppBar(
      title: 'Personel',
      eyebrow: 'SALON SAHİBİ',
      icon: Icons.badge_outlined,
      actions: [IconButton(onPressed: _busy ? null : () => setState(_refresh), icon: const Icon(Icons.refresh_rounded))],
    ),
    body: ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 28), children: [
      const Mix4PageHeader(
        eyebrow: 'PERSONEL YÖNETİMİ',
        title: 'Atamalar',
        subtitle: 'PT ve diyetisyenleri üyelere ata; aktiflik durumunu yönet.',
      ),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: _busy ? null : _createAssignment,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('PT / diyetisyen danışanı ata'),
      ),
      const SizedBox(height: 22),
      const Mix4SectionTitle(title: 'Mevcut atamalar'),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _assignments,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const LinearProgressIndicator();
          if (snapshot.hasError) return const Mix4EmptyState(icon: Icons.cloud_off_rounded, title: 'Atamalar yüklenemedi', message: 'Bağlantını kontrol edip yeniden dene.');
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) return const Mix4EmptyState(icon: Icons.link_off_rounded, title: 'Henüz atama yok', message: 'PT veya diyetisyen atamak için yukarıdaki butonu kullan.');
          return Column(children: rows.map((a) {
            final staff = a['staff'] as Map? ?? {};
            final member = a['member'] as Map? ?? {};
            final role = a['staff_role'] == 'pt' ? 'PT' : 'Diyetisyen';
            final active = a['active'] == true;
            return Card(child: ListTile(
              leading: Mix4IconBadge(icon: a['staff_role'] == 'pt' ? Icons.fitness_center_rounded : Icons.restaurant_rounded),
              title: Text(member['full_name'] as String? ?? 'Üye'),
              subtitle: Text('$role • ${staff['full_name'] ?? 'Personel'} • ${active ? 'Aktif' : 'Pasif'}'),
              trailing: Switch(value: active, onChanged: _busy ? null : (v) => _setActive(a['id'] as String, v)),
            ));
          }).toList());
        },
      ),
      const SizedBox(height: 22),
      const Mix4SectionTitle(title: 'Personel hesapları'),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _staff,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const LinearProgressIndicator();
          if (snapshot.hasError) return const Mix4EmptyState(icon: Icons.cloud_off_rounded, title: 'Personel yüklenemedi', message: 'Bağlantını kontrol edip yeniden dene.');
          return Column(children: (snapshot.data ?? []).map((s) => ListTile(
            leading: const Mix4IconBadge(icon: Icons.badge_outlined),
            title: Text(s['full_name'] as String? ?? 'Personel'),
            subtitle: Text('${s['role'] == 'pt' ? 'Personal Trainer' : 'Diyetisyen'} • ${s['phone'] ?? 'Telefon yok'}'),
          )).toList());
        },
      ),
    ]),
  );
}
