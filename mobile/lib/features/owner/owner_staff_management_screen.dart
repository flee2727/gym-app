import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../staff/staff_application_screen.dart';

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
  late Future<List<Map<String, dynamic>>> _presence;
  bool _busy = false;

  @override
  void initState() { super.initState(); _refresh(); }

  void _refresh() {
    _staff = _client.from('profiles').select('id,full_name,phone,role')
      .inFilter('role', ['pt', 'dietitian', 'reception']).order('full_name')
      .then((r) => List<Map<String, dynamic>>.from(r));
    _members = _client.from('profiles').select('id,full_name,phone')
      .eq('role', 'member').order('full_name')
      .then((r) => List<Map<String, dynamic>>.from(r));
    _presence = _client.from('staff_presence')
      .select('id,staff_id,checked_in_at,staff:profiles!staff_presence_staff_id_fkey(full_name)')
      .isFilter('checked_out_at', null)
      .order('checked_in_at', ascending: false)
      .then((r) => List<Map<String, dynamic>>.from(r));
    _assignments = _client.from('pt_assignments')
      .select('id,staff_id,member_id,staff_role,active,starts_on,ends_on,staff:profiles!pt_assignments_staff_id_fkey(full_name),member:profiles!pt_assignments_member_id_fkey(full_name)')
      .order('created_at', ascending: false)
      .then((r) => List<Map<String, dynamic>>.from(r));
  }

  Future<void> _createAssignment() async {
    final staff = await _staff;
    final members = await _members;
    if (!mounted) return;
    final assignableStaff = staff
        .where((s) => s['role'] == 'pt' || s['role'] == 'dietitian')
        .toList();
    if (assignableStaff.isEmpty || members.isEmpty) {
      _message(assignableStaff.isEmpty
          ? 'Önce bir üye hesabını PT veya diyetisyen olarak yetkilendir.'
          : 'Atama için en az bir üye hesabı gerekli.');
      return;
    }
    String? staffId = assignableStaff.first['id'] as String;
    String? memberId = members.first['id'] as String;
    String role = assignableStaff.first['role'] as String;
    DateTime startsOn = DateTime.now();
    DateTime endsOn = DateTime.now().add(const Duration(days: 30));
    String dateLabel(DateTime value) => '${value.day.toString().padLeft(2, '0')}.${value.month.toString().padLeft(2, '0')}.${value.year}';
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
              final matching = assignableStaff.where((s) => s['role'] == role).toList();
              staffId = matching.isEmpty ? null : matching.first['id'] as String;
            }),
          ),
          DropdownButtonFormField<String>(
            value: staffId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Personel'),
            items: assignableStaff.where((s) => s['role'] == role).map((s) => DropdownMenuItem(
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
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Başlangıç tarihi'),
            subtitle: Text(dateLabel(startsOn)),
            trailing: const Icon(Icons.calendar_today),
            onTap: () async {
              final picked = await showDatePicker(
                context: ctx, initialDate: startsOn,
                firstDate: DateTime(2020), lastDate: DateTime(2100),
              );
              if (picked != null) refresh(() {
                startsOn = DateTime(picked.year, picked.month, picked.day);
                if (endsOn.isBefore(startsOn)) endsOn = startsOn;
              });
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Bitiş tarihi'),
            subtitle: Text(dateLabel(endsOn)),
            trailing: const Icon(Icons.event_available),
            onTap: () async {
              final picked = await showDatePicker(
                context: ctx, initialDate: endsOn,
                firstDate: startsOn, lastDate: DateTime(2100),
              );
              if (picked != null) refresh(() => endsOn = DateTime(picked.year, picked.month, picked.day));
            },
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
        'starts_on': startsOn.toIso8601String().substring(0, 10),
        'ends_on': endsOn.toIso8601String().substring(0, 10),
      }, onConflict: 'staff_id,member_id,staff_role');
      if (mounted) { _message('Danışan ataması kaydedildi.'); setState(_refresh); }
    } catch (error) {
      if (mounted) _message('Atama kaydedilemedi: $error');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _authorizeStaff() async {
    final members = await _members;
    if (!mounted) return;
    if (members.isEmpty) {
      _message('Önce kişinin üye hesabıyla kayıt olması gerekiyor.');
      return;
    }
    String? memberId = members.first['id'] as String;
    String role = 'pt';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
        title: const Text('Personel hesabını yetkilendir'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Kişi önce normal üye hesabı oluşturur. Salon sahibi bu hesaba personel yetkisi verir.'),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: memberId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Mevcut üye hesabı'),
            items: members.map((m) => DropdownMenuItem(
              value: m['id'] as String,
              child: Text(m['full_name'] as String? ?? 'Üye', overflow: TextOverflow.ellipsis),
            )).toList(),
            onChanged: (v) => refresh(() => memberId = v),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: role,
            decoration: const InputDecoration(labelText: 'Personel yetkisi'),
            items: const [
              DropdownMenuItem(value: 'pt', child: Text('Personal Trainer')),
              DropdownMenuItem(value: 'dietitian', child: Text('Diyetisyen')),
              DropdownMenuItem(value: 'reception', child: Text('Resepsiyon')),
            ],
            onChanged: (v) => refresh(() => role = v ?? 'pt'),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Yetki ver')),
        ],
      )),
    );
    if (ok != true || memberId == null) return;
    setState(() => _busy = true);
    try {
      await _client.rpc('owner_set_staff_role', params: {
        'target_user': memberId,
        'target_role': role,
      });
      if (mounted) {
        _message('Personel yetkisi verildi. Kişi Personel Girişi ekranını kullanabilir.');
        setState(_refresh);
      }
    } catch (error) {
      if (mounted) _message('Yetki verilemedi: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _revokeStaffRole(String userId) async {
    setState(() => _busy = true);
    try {
      await _client.rpc('owner_set_staff_role', params: {
        'target_user': userId,
        'target_role': 'member',
      });
      if (mounted) {
        _message('Personel yetkisi kaldırıldı. Hesap yeniden üye olarak giriş yapar.');
        setState(_refresh);
      }
    } catch (_) {
      if (mounted) _message('Personel yetkisi kaldırılamadı.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setActive(String id, bool active) async {
    setState(() => _busy = true);
    try {
      await _client.from('pt_assignments').update({'active': active}).eq('id', id);
      if (mounted) setState(_refresh);
    } catch (error) {
      if (mounted) _message('Atama durumu değiştirilemedi: $error');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Personel ve danışan yönetimi'), actions: [
      IconButton(onPressed: _busy ? null : () => setState(_refresh), icon: const Icon(Icons.refresh)),
    ]),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      OutlinedButton.icon(onPressed: _busy ? null : () async { await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StaffApplicationScreen(review: true))); if (mounted) setState(_refresh); }, icon: const Icon(Icons.inbox_outlined), label: const Text('Personel başvuruları')),
      const SizedBox(height: 8),
      FilledButton.icon(
        onPressed: _busy ? null : _authorizeStaff,
        icon: const Icon(Icons.verified_user_outlined),
        label: const Text('Personel hesabını yetkilendir'),
      ),
      const SizedBox(height: 8),
      FilledButton.icon(
        onPressed: _busy ? null : _createAssignment,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('PT / diyetisyen danışanı ata'),
      ),
      const SizedBox(height: 16),
      Text('Şu an salonda olan PT’ler', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _presence,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const LinearProgressIndicator();
          if (snapshot.hasError) return const ListTile(title: Text('PT salon durumları yüklenemedi.'));
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) return const Card(child: ListTile(leading: Icon(Icons.meeting_room_outlined), title: Text('Şu anda salonda olduğunu bildiren PT yok.')));
          return Column(children: rows.map((row) {
            final staff = row['staff'] as Map? ?? {};
            final entered = DateTime.tryParse(row['checked_in_at']?.toString() ?? '')?.toLocal();
            final time = entered == null ? 'Saat bilgisi yok' : '${entered.day}.${entered.month} • ${entered.hour.toString().padLeft(2, '0')}:${entered.minute.toString().padLeft(2, '0')}';
            return Card(child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.fitness_center)),
              title: Text(staff['full_name']?.toString() ?? 'PT'),
              subtitle: Text('Salonda • Giriş $time'),
              trailing: const Icon(Icons.circle, color: Color(0xFF8BD5A8), size: 12),
            ));
          }).toList());
        },
      ),
      const SizedBox(height: 18),
      Text('Mevcut atamalar', style: Theme.of(context).textTheme.titleLarge),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _assignments,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const LinearProgressIndicator();
          if (snapshot.hasError) return const ListTile(title: Text('Atamalar yüklenemedi.'));
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) return const ListTile(title: Text('Henüz personel-danışan ataması yok.'));
          return Column(children: rows.map((a) {
            final staff = a['staff'] as Map? ?? {};
            final member = a['member'] as Map? ?? {};
            final role = a['staff_role'] == 'pt' ? 'PT' : 'Diyetisyen';
            final active = a['active'] == true;
            return Card(child: Column(children: [
              ListTile(
                leading: Icon(a['staff_role'] == 'pt' ? Icons.fitness_center : Icons.restaurant),
                title: Text(member['full_name'] as String? ?? 'Üye'),
                subtitle: Text('$role • ${staff['full_name'] ?? 'Personel'} • ${active ? 'Aktif' : 'Pasif'}\\n${a['starts_on'] ?? '—'} → ${a['ends_on'] ?? 'Süresiz'}'),
                trailing: Switch(value: active, onChanged: _busy ? null : (v) => _setActive(a['id'] as String, v)),
              ),
              if (a['staff_role'] == 'pt') FutureBuilder<List<Map<String, dynamic>>>(
                future: _client.from('workout_programs')
                    .select('id,name,starts_on,active')
                    .eq('pt_id', a['staff_id'])
                    .eq('member_id', a['member_id'])
                    .order('starts_on', ascending: false)
                    .then((rows) => List<Map<String, dynamic>>.from(rows)),
                builder: (context, programs) {
                  if (programs.connectionState != ConnectionState.done) {
                    return const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator());
                  }
                  if (programs.hasError) return const ListTile(dense: true, title: Text('Program bilgisi yüklenemedi.'));
                  final items = programs.data ?? [];
                  if (items.isEmpty) return const ListTile(dense: true, title: Text('Henüz PT programı oluşturulmamış.'));
                  return Column(children: items.map((p) => ListTile(
                    dense: true,
                    leading: const Icon(Icons.event_note),
                    title: Text(p['name']?.toString() ?? 'Antrenman programı'),
                    subtitle: Text('${p['starts_on'] ?? 'Başlangıç yok'} • ${p['active'] == true ? 'Aktif' : 'Pasif'}'),
                  )).toList());
                },
              ),
            ]));
          }).toList());
        },
      ),
      const SizedBox(height: 16),
      Text('Personel hesapları', style: Theme.of(context).textTheme.titleLarge),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _staff,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const LinearProgressIndicator();
          if (snapshot.hasError) return const ListTile(title: Text('Personel listesi yüklenemedi.'));
          return Column(children: (snapshot.data ?? []).map((s) {
            final role = s['role'] as String? ?? 'pt';
            final label = role == 'pt' ? 'Personal Trainer' : role == 'dietitian' ? 'Diyetisyen' : 'Resepsiyon';
            return ListTile(
              leading: const CircleAvatar(child: Icon(Icons.badge_outlined)),
              title: Text(s['full_name'] as String? ?? 'Personel'),
              subtitle: Text('$label • ${s['phone'] ?? 'Telefon yok'}'),
              trailing: PopupMenuButton<String>(
                enabled: !_busy,
                onSelected: (value) {
                  if (value == 'revoke') _revokeStaffRole(s['id'] as String);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'revoke', child: Text('Personel yetkisini kaldır')),
                ],
              ),
            );
          }).toList());
        },
      ),
    ]),
  );
}
