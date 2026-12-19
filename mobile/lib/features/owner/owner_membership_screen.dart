import 'package:flutter/material.dart';
import '../../core/widgets/profile_avatar.dart';
import '../../core/widgets/settled_dialog.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class OwnerMembershipScreen extends StatefulWidget {
  const OwnerMembershipScreen({super.key});
  @override
  State<OwnerMembershipScreen> createState() => _OwnerMembershipScreenState();
}

class _OwnerMembershipScreenState extends State<OwnerMembershipScreen> {
  final _client = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _packages;
  late Future<List<Map<String, dynamic>>> _members;
  late Future<List<Map<String, dynamic>>> _activeMemberships;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    _packages = _client.from('membership_packages')
        .select('id,name,duration_days,price,active')
        .order('created_at', ascending: false)
        .then((rows) => List<Map<String, dynamic>>.from(rows));
    _activeMemberships = _client.from('memberships')
        .select('id,member_id,starts_at,ends_at,membership_packages(name),profiles(full_name,phone)')
        .eq('status', 'active')
        .order('ends_at')
        .then((rows) => List<Map<String, dynamic>>.from(rows));
    _members = _client.from('profiles')
        .select('id,full_name,phone')
        .eq('role', 'member')
        .order('full_name')
        .then((rows) => List<Map<String, dynamic>>.from(rows));
  }

  Future<void> _createPackage() async {
    final name = TextEditingController();
    final days = TextEditingController(text: '30');
    final price = TextEditingController(text: '0');
    final ok = await showSettledDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Üyelik paketi oluştur'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Paket adı')),
          TextField(controller: days, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Süre (gün)')),
          TextField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Fiyat (₺)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Oluştur')),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty &&
        (int.tryParse(days.text) ?? 0) > 0 && (double.tryParse(price.text.replaceAll(',', '.')) ?? -1) >= 0) {
      try {
        await _client.from('membership_packages').insert({
          'name': name.text.trim(),
          'duration_days': int.parse(days.text),
          'price': double.parse(price.text.replaceAll(',', '.')),
          'active': true,
        });
        if (mounted) setState(_refresh);
      } catch (_) {
        if (mounted) _message('Paket oluşturulamadı. Veritabanı yetkilerini kontrol et.');
      }
    }
    name.dispose(); days.dispose(); price.dispose();
  }


  Future<void> _editPackage(Map<String, dynamic> package) async {
    final name = TextEditingController(text: package['name']?.toString() ?? '');
    final days = TextEditingController(text: package['duration_days']?.toString() ?? '30');
    final price = TextEditingController(text: package['price']?.toString() ?? '0');
    final ok = await showSettledDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Üyelik paketini düzenle'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Paket adı')),
          TextField(controller: days, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Süre (gün)')),
          TextField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Fiyat (₺)')),
          const SizedBox(height: 8),
          const Text('Kaydedildiğinde yeni fiyat Paketler ekranında üyelere gösterilir.',
            style: TextStyle(color: Colors.grey, fontSize: 12)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Değişiklikleri kaydet')),
        ],
      ),
    );
    final parsedDays = int.tryParse(days.text);
    final parsedPrice = double.tryParse(price.text.replaceAll(',', '.'));
    if (ok == true && name.text.trim().isNotEmpty &&
        parsedDays != null && parsedDays > 0 &&
        parsedPrice != null && parsedPrice >= 0) {
      setState(() => _busy = true);
      try {
        await _client.from('membership_packages').update({
          'name': name.text.trim(),
          'duration_days': parsedDays,
          'price': parsedPrice,
        }).eq('id', package['id']);
        if (mounted) {
          _message('Paket ve fiyat güncellendi. Üyeler yeni fiyatı görebilir.');
          setState(_refresh);
        }
      } catch (_) {
        if (mounted) _message('Paket güncellenemedi. Salon sahibi yetkisini kontrol edin.');
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    } else if (ok == true && mounted) {
      _message('Paket adı, gün ve fiyat bilgilerini kontrol edin.');
    }
    name.dispose(); days.dispose(); price.dispose();
  }

  Future<void> _togglePackage(String id, bool active) async {
    try {
      await _client.from('membership_packages').update({'active': !active}).eq('id', id);
      if (mounted) setState(_refresh);
    } catch (_) {
      if (mounted) _message('Paket durumu güncellenemedi.');
    }
  }

  Future<void> _assignMembership() async {
    final members = await _members;
    final packages = (await _packages).where((p) => p['active'] == true).toList();
    if (!mounted) return;
    if (members.isEmpty || packages.isEmpty) {
      _message('Atama için en az bir üye ve aktif paket gerekli.');
      return;
    }
    String? memberId = members.first['id'] as String;
    String? packageId = packages.first['id'] as String;
    DateTime starts = DateTime.now();
    final ok = await showSettledDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: const Text('Üyelik tanımla'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            value: memberId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Üye'),
            items: members.map((m) => DropdownMenuItem(
              value: m['id'] as String,
              child: Text(m['full_name'] as String? ?? 'Üye', overflow: TextOverflow.ellipsis),
            )).toList(),
            onChanged: (v) => setDialog(() => memberId = v),
          ),
          DropdownButtonFormField<String>(
            value: packageId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Paket'),
            items: packages.map((p) => DropdownMenuItem(
              value: p['id'] as String,
              child: Text('${p['name']} • ${p['duration_days']} gün'),
            )).toList(),
            onChanged: (v) => setDialog(() => packageId = v),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Başlangıç tarihi'),
            subtitle: Text('${starts.day.toString().padLeft(2, '0')}.${starts.month.toString().padLeft(2, '0')}.${starts.year}'),
            onTap: () async {
              final date = await showDatePicker(
                context: ctx,
                initialDate: starts,
                firstDate: DateTime.now().subtract(const Duration(days: 365)),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (date != null) setDialog(() => starts = date);
            },
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Üyeliği tanımla')),
        ],
      )),
    );
    if (ok == true && memberId != null && packageId != null) {
      setState(() => _busy = true);
      try {
        await _client.rpc('owner_assign_membership', params: {
          'target_member': memberId,
          'target_package': packageId,
          'starts_on': starts.toUtc().toIso8601String(),
        });
        if (mounted) {
          _message('Üyelik kaydı oluşturuldu.');
          setState(_refresh);
        }
      } catch (_) {
        if (mounted) _message('Üyelik tanımlanamadı. Üyeyi ve veritabanı migration durumunu kontrol et.');
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
  }

  Future<void> _endMembership(String id) async {
    setState(() => _busy = true);
    try {
      await _client.rpc('owner_end_membership', params: {'target_membership': id});
      if (mounted) { _message('Üyelik sonlandırıldı.'); setState(_refresh); }
    } catch (_) {
      if (mounted) _message('Üyelik sonlandırılamadı. Yetkiyi ve migration durumunu kontrol et.');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Üyelik ve paket yönetimi'),
      actions: [IconButton(onPressed: () => setState(_refresh), icon: const Icon(Icons.refresh))],
    ),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      FilledButton.icon(
        onPressed: _busy ? null : _assignMembership,
        icon: const Icon(Icons.card_membership),
        label: const Text('Üyeye paket tanımla'),
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: _busy ? null : _createPackage,
        icon: const Icon(Icons.add),
        label: const Text('Yeni paket oluştur'),
      ),
      const Divider(height: 32),
      Text('Paketler', style: Theme.of(context).textTheme.titleLarge),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _packages,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const LinearProgressIndicator();
          if (snapshot.hasError) return const ListTile(title: Text('Paketler yüklenemedi.'));
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) return const ListTile(title: Text('Henüz paket oluşturulmadı.'));
          return Column(children: rows.map((p) => Card(child: ListTile(
            onTap: _busy ? null : () => _editPackage(p),
            leading: const Icon(Icons.loyalty),
            title: Text(p['name'] as String),
            subtitle: Text('${p['duration_days']} gün • ${p['price']} ₺  • Düzenlemek için dokun'),
            trailing: Switch(
              value: p['active'] == true,
              onChanged: _busy ? null : (_) => _togglePackage(p['id'] as String, p['active'] == true),
            ),
          ))).toList());
        },
      ),
      const Divider(height: 32),
      Text('Aktif üyelikler', style: Theme.of(context).textTheme.titleLarge),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _activeMemberships,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const LinearProgressIndicator();
          if (snapshot.hasError) return const ListTile(title: Text('Aktif üyelikler yüklenemedi.'));
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) return const ListTile(title: Text('Aktif üyelik bulunamadı.'));
          return Column(children: rows.map((m) {
            final profile = m['profiles'] as Map? ?? {};
            final pack = m['membership_packages'] as Map? ?? {};
            final end = DateTime.tryParse(m['ends_at']?.toString() ?? '')?.toLocal();
            final endLabel = end == null ? '-' : '${end.day}.${end.month}.${end.year}';
            return Card(child: ListTile(
              title: Text(profile['full_name']?.toString() ?? 'Üye'),
              subtitle: Text('${pack['name'] ?? 'Paket'} • Bitiş: $endLabel'),
              trailing: IconButton(tooltip: 'Üyeliği sonlandır', onPressed: _busy ? null : () => _endMembership(m['id'] as String), icon: const Icon(Icons.block)),
            ));
          }).toList());
        },
      ),
      const Divider(height: 32),
      Text('Üye listesi', style: Theme.of(context).textTheme.titleLarge),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _members,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const LinearProgressIndicator();
          final rows = snapshot.data ?? [];
          return Column(children: rows.map((m) => ListTile(
            leading: ProfileAvatar(userId: m['id'].toString()),
            title: Text(m['full_name'] as String? ?? 'Üye'),
            subtitle: Text(m['phone'] as String? ?? 'Telefon yok'),
          )).toList());
        },
      ),
    ]),
  );
}
