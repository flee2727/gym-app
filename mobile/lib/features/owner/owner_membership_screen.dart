import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/mix4_ui.dart';
import '../../core/widgets/settled_dialog.dart';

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
    } else if (ok == true && mounted) {
      _message('Paket adı, süre ve fiyatı kontrol et.');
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
    try {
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
    } catch (_) {
      if (mounted) _message('Üyeler veya paketler yüklenemedi.');
    }
  }

  Future<void> _endMembership(String id) async {
    final confirmed = await showSettledDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Üyeliği sonlandır'),
        content: const Text('Bu üyeliği hemen sonlandırmak istediğine emin misin? Üye, yeni bir üyelik tanımlanana kadar üye alanına giremez.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sonlandır')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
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
    appBar: mix4AppBar(
      title: 'Üyelik',
      eyebrow: 'SALON SAHİBİ',
      icon: Icons.card_membership_rounded,
      actions: [IconButton(onPressed: () => setState(_refresh), icon: const Icon(Icons.refresh_rounded))],
    ),
    body: ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 28), children: [
      const Mix4PageHeader(
        eyebrow: 'ÜYELİK YÖNETİMİ',
        title: 'Paketler',
        subtitle: 'Paket oluştur, üyeye tanımla ve aktif üyelikleri yönet.',
      ),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: _busy ? null : _assignMembership,
        icon: const Icon(Icons.card_membership_rounded),
        label: const Text('Üyeye paket tanımla'),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: _busy ? null : _createPackage,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Yeni paket oluştur'),
      ),
      const SizedBox(height: 22),
      const Mix4SectionTitle(title: 'Paketler'),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _packages,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const LinearProgressIndicator();
          if (snapshot.hasError) return const Mix4EmptyState(icon: Icons.cloud_off_rounded, title: 'Paketler yüklenemedi', message: 'Bağlantını kontrol edip yeniden dene.');
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) return const Mix4EmptyState(icon: Icons.loyalty_outlined, title: 'Henüz paket yok', message: 'Yeni paket oluşturarak başla.');
          return Column(children: rows.map((p) => Card(child: ListTile(
            leading: const Mix4IconBadge(icon: Icons.loyalty_rounded),
            title: Text(p['name'] as String),
            subtitle: Text('${p['duration_days']} gün • ${p['price']} ₺'),
            trailing: Switch(
              value: p['active'] == true,
              onChanged: _busy ? null : (_) => _togglePackage(p['id'] as String, p['active'] == true),
            ),
          ))).toList());
        },
      ),
      const SizedBox(height: 22),
      const Mix4SectionTitle(title: 'Aktif üyelikler'),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _activeMemberships,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const LinearProgressIndicator();
          if (snapshot.hasError) return const Mix4EmptyState(icon: Icons.cloud_off_rounded, title: 'Aktif üyelikler yüklenemedi', message: 'Bağlantını kontrol edip yeniden dene.');
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) return const Mix4EmptyState(icon: Icons.card_membership_rounded, title: 'Aktif üyelik yok', message: 'Üyeye paket tanımladığında burada görünecek.');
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
      const SizedBox(height: 22),
      const Mix4SectionTitle(title: 'Üye listesi'),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _members,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const LinearProgressIndicator();
          final rows = snapshot.data ?? [];
          return Column(children: rows.map((m) => ListTile(
            leading: const Mix4IconBadge(icon: Icons.person_outline_rounded),
            title: Text(m['full_name'] as String? ?? 'Üye'),
            subtitle: Text(m['phone'] as String? ?? 'Telefon yok'),
          )).toList());
        },
      ),
    ]),
  );
}
