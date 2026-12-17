import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/motion_feedback.dart';

class OwnerMembersScreen extends StatefulWidget {
  const OwnerMembersScreen({super.key});
  @override
  State<OwnerMembersScreen> createState() => _OwnerMembersScreenState();
}

class _OwnerMembersScreenState extends State<OwnerMembersScreen> {
  final _client = Supabase.instance.client;
  final _search = TextEditingController();
  late Future<List<Map<String, dynamic>>> _members;
  String _filter = 'Tümü';

  @override
  void initState() {
    super.initState();
    _members = _load();
    _search.addListener(() { if (mounted) setState(() {}); });
  }

  Future<List<Map<String, dynamic>>> _load() async {
    // Supabase REST returns a bounded page by default. Fetch every page so the
    // owner directory does not silently stop at the API row limit.
    const pageSize = 500;
    final members = <Map<String, dynamic>>[];
    var offset = 0;
    while (true) {
      final page = await _client.from('profiles')
        .select('id,full_name,phone,role,created_at')
        .eq('role', 'member')
        .order('full_name')
        .range(offset, offset + pageSize - 1);
      final batch = List<Map<String, dynamic>>.from(page);
      members.addAll(batch);
      if (batch.length < pageSize) break;
      offset += pageSize;
    }
    if (members.isEmpty) return members;

    // Keep each IN query reasonably small and preserve newest-membership-first
    // ordering when selecting the current membership for each member.
    final latest = <String, Map<String, dynamic>>{};
    for (var start = 0; start < members.length; start += 100) {
      final ids = members.skip(start).take(100).map((m) => m['id'] as String).toList();
      final rows = await _client.from('memberships')
        .select('member_id,starts_at,ends_at,status,membership_packages(name)')
        .inFilter('member_id', ids)
        .order('starts_at', ascending: false);
      for (final row in rows) {
        latest.putIfAbsent(row['member_id'] as String, () => Map<String, dynamic>.from(row));
      }
    }
    return members.map((m) => {...m, 'membership': latest[m['id']]}).toList();
  }

  String _status(Map<String, dynamic> member) {
    final m = member['membership'] as Map<String, dynamic>?;
    if (m == null) return 'Üyelik yok';
    if (m['status'] != 'active') return 'Pasif';
    final start = DateTime.tryParse(m['starts_at']?.toString() ?? '');
    final end = DateTime.tryParse(m['ends_at']?.toString() ?? '');
    final now = DateTime.now();
    if (start != null && start.isAfter(now)) return 'Başlayacak';
    if (end != null && end.isBefore(now)) return 'Süresi dolmuş';
    return 'Aktif';
  }

  List<Map<String, dynamic>> _filtered(List<Map<String, dynamic>> rows) {
    final q = _search.text.trim().toLowerCase();
    return rows.where((m) {
      final status = _status(m);
      final matchesFilter = _filter == 'Tümü' ||
        (_filter == 'Aktif' && status == 'Aktif') ||
        (_filter == 'Pasif' && status != 'Aktif');
      final text = '${m['full_name'] ?? ''} ${m['phone'] ?? ''}'.toLowerCase();
      return matchesFilter && (q.isEmpty || text.contains(q));
    }).toList();
  }

  String _createdDate(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    if (parsed == null) return '—';
    return '${parsed.day.toString().padLeft(2, '0')}.${parsed.month.toString().padLeft(2, '0')}.${parsed.year}';
  }

  void _showMember(Map<String, dynamic> member) {
    final membership = member['membership'] as Map<String, dynamic>?;
    final pack = membership?['membership_packages'] as Map?;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(member['full_name']?.toString() ?? 'İsimsiz üye', style: Theme.of(ctx).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 14),
            _info(Icons.phone_outlined, member['phone']?.toString() ?? 'Telefon bilgisi yok'),
            _info(Icons.card_membership_outlined, pack?['name']?.toString() ?? 'Üyelik paketi yok'),
            _info(Icons.verified_outlined, _status(member)),
            _info(Icons.calendar_today_outlined, 'Kayıt: ${_createdDate(member['created_at'])}'),
            const SizedBox(height: 10),
            const Text('Bu ekranda yalnızca üyelik ve iletişim özeti gösterilir. Sağlık ve özel danışmanlık kayıtları kendi yetki sınırlarında kalır.',
              style: TextStyle(fontSize: 12, color: Colors.grey, height: 1.4)),
          ]),
        ),
      ),
    );
  }

  Widget _info(IconData icon, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(children: [Icon(icon, size: 19), const SizedBox(width: 12), Expanded(child: Text(value))]),
  );

  @override
  void dispose() { _search.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('ÜYE YÖNETİMİ'), actions: [
      IconButton(onPressed: () => setState(() => _members = _load()), icon: const Icon(Icons.refresh)),
    ]),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _members,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Üye listesi yüklenemedi. Supabase profil yetkilerini kontrol et.')));
        final all = snapshot.data ?? [];
        final rows = _filtered(all);
        final active = all.where((m) => _status(m) == 'Aktif').length;
        return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF263B50), Color(0xFF142236)]),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('ÜYE PORTFÖYÜ', style: TextStyle(color: Color(0xFFA6FF00), fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
              const SizedBox(height: 8),
              Text('${all.length} üye', style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text('$active aktif üyelik', style: const TextStyle(color: Colors.white70)),
            ]),
          ),
          const SizedBox(height: 14),
          TextField(controller: _search, decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search), hintText: 'İsim veya telefon ara…',
            suffixIcon: _search.text.isEmpty ? null : IconButton(onPressed: _search.clear, icon: const Icon(Icons.close)),
          )),
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: ['Tümü', 'Aktif', 'Pasif'].map((v) => ChoiceChip(
            label: Text(v), selected: _filter == v, onSelected: (_) => setState(() => _filter = v),
          )).toList()),
          const SizedBox(height: 12),
          Row(children: [
            const Expanded(child: Text('TÜM ÜYELER', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.1))),
            Text('${rows.length} kayıt', style: const TextStyle(color: Colors.grey, fontSize: 12)),
          ]),
          const SizedBox(height: 8),
          if (rows.isEmpty) const Card(child: ListTile(title: Text('Bu filtrede üye bulunamadı.'))),
          ...rows.asMap().entries.map((entry) {
            final index = entry.key;
            final m = entry.value;
            final status = _status(m);
            final pack = (m['membership'] as Map<String, dynamic>?)?['membership_packages'] as Map?;
            return AnimatedEntrance(
              delay: Duration(milliseconds: (index % 10) * 42),
              duration: const Duration(milliseconds: 430),
              child: Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                onTap: () => _showMember(m),
                leading: CircleAvatar(child: Text((m['full_name']?.toString().trim().isNotEmpty ?? false) ? m['full_name'].toString().trim()[0].toUpperCase() : '?')),
                title: Text(m['full_name']?.toString() ?? 'İsimsiz üye', style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text('${m['phone'] ?? 'Telefon yok'} • ${pack?['name'] ?? status}'),
                trailing: const Icon(Icons.chevron_right),
              ),
            ));
          }),
        ]);
      },
    ),
  );
}
