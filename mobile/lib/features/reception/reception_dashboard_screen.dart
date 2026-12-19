import '../../core/notifications/push_service.dart';
import 'package:flutter/material.dart';
import '../../core/widgets/profile_avatar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/adaptive_role_scaffold.dart';
import '../staff/group_attendance_screen.dart';
import '../staff/pt_member_progress_screen.dart';
import '../owner/operations_reports_screen.dart';
import '../owner/owner_staff_calendar_screen.dart';

class ReceptionDashboardScreen extends StatefulWidget {
  const ReceptionDashboardScreen({super.key});
  @override
  State<ReceptionDashboardScreen> createState() => _ReceptionDashboardScreenState();
}

class _ReceptionDashboardScreenState extends State<ReceptionDashboardScreen> {
  final _client = Supabase.instance.client;
  final _search = TextEditingController();
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _members = [];

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadMembers() async {
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await _client.from('profiles')
          .select('id,full_name,phone')
          .eq('role', 'member')
          .order('full_name')
          .limit(500);
      if (mounted) setState(() => _members = List<Map<String, dynamic>>.from(rows));
    } catch (_) {
      if (mounted) setState(() => _error = 'Üye listesi yüklenemedi. Resepsiyon erişim izinlerini kontrol edin.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> get _filtered {
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return _members;
    return _members.where((m) =>
      (m['full_name'] as String? ?? '').toLowerCase().contains(q) ||
      (m['phone'] as String? ?? '').toLowerCase().contains(q)
    ).toList();
  }

  Future<Map<String, dynamic>> _membership(String memberId) async {
    final rows = await _client.from('memberships')
        .select('id,status,starts_at,ends_at,membership_packages(name)')
        .eq('member_id', memberId)
        .order('ends_at', ascending: false)
        .limit(1);
    return rows.isEmpty ? <String, dynamic>{} : Map<String, dynamic>.from(rows.first);
  }

  Future<Map<String, dynamic>?> _openCheckin(String memberId) async {
    final rows = await _client.from('checkins')
        .select('id,checked_in_at')
        .eq('member_id', memberId)
        .isFilter('checked_out_at', null)
        .order('checked_in_at', ascending: false)
        .limit(1);
    return rows.isEmpty ? null : Map<String, dynamic>.from(rows.first);
  }

  Future<Map<String, dynamic>?> _activeFreeze(String memberId) async {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final rows = await _client.from('freeze_requests')
        .select('starts_on,ends_on')
        .eq('member_id', memberId)
        .eq('status', 'approved')
        .lte('starts_on', today)
        .gte('ends_on', today)
        .limit(1);
    return rows.isEmpty ? null : Map<String, dynamic>.from(rows.first);
  }

  bool _hasValidMembership(Map<String, dynamic> membership) {
    if (membership['status'] != 'active') return false;
    final start = DateTime.tryParse(membership['starts_at']?.toString() ?? '');
    final end = DateTime.tryParse(membership['ends_at']?.toString() ?? '');
    final now = DateTime.now();
    return start != null && end != null && !now.isBefore(start) && now.isBefore(end);
  }

  Future<void> _showMember(Map<String, dynamic> member) async {
    final id = member['id'] as String;
    setState(() => _loading = true);
    try {
      final results = await Future.wait([_membership(id), _openCheckin(id), _activeFreeze(id)]);
      // Future.wait returns a nullable common type because the three queries
      // have different result nullability. Restore each query's declared type.
      final membership = results[0] as Map<String, dynamic>;
      final checkin = results[1] as Map<String, dynamic>?;
      final freeze = results[2] as Map<String, dynamic>?;
      if (!mounted) return;
      final valid = _hasValidMembership(membership);
      final frozen = freeze != null;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => SafeArea(child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(member['full_name'] as String? ?? 'Üye', style: Theme.of(context).textTheme.titleLarge),
            Text(member['phone'] as String? ?? 'Telefon kayıtlı değil'),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(frozen ? Icons.pause_circle : valid ? Icons.verified : Icons.warning_amber, color: frozen ? Colors.orange : valid ? Colors.green : Colors.orange),
              title: Text(frozen ? 'Üyelik şu anda dondurulmuş' : valid ? 'Üyelik aktif' : 'Geçerli aktif üyelik bulunamadı'),
              subtitle: Text(frozen ? 'Dondurma: ${freeze['starts_on']} – ${freeze['ends_on']}' : membership.isEmpty ? 'Üyelik kaydı yok' : 'Bitiş: ${membership['ends_at']}'),
            ),
            if (checkin != null) ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.login),
              title: const Text('Şu anda salonda'),
              subtitle: Text('Giriş: ${checkin['checked_in_at']}'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed:() {Navigator.pop(sheetContext);Navigator.of(context).push(MaterialPageRoute(builder:(_)=>PtMemberProgressScreen(memberId:id,memberName:member['full_name'] as String? ?? 'Üye',showWorkoutHistory:false)));},icon:const Icon(Icons.fact_check_outlined),label:const Text('İzinli ölçüm kayıtları')),
            if (checkin == null)
              FilledButton.icon(
                onPressed: !valid || frozen ? null : () async {
                  try {
                    await _client.rpc('reception_checkin', params: {'target_member': id});
                    if (sheetContext.mounted) Navigator.pop(sheetContext);
                    if (mounted) _message('Giriş kaydedildi.');
                  } catch (_) { if (mounted) _message('Giriş kaydedilemedi. Tekrar kontrol edin.'); }
                },
                icon: const Icon(Icons.login), label: const Text('Giriş kaydet'),
              )
            else
              FilledButton.icon(
                onPressed: () async {
                  try {
                    await _client.rpc('reception_checkout', params: {'target_checkin': checkin['id']});
                    if (sheetContext.mounted) Navigator.pop(sheetContext);
                    if (mounted) _message('Çıkış kaydedildi.');
                  } catch (_) { if (mounted) _message('Çıkış kaydedilemedi. Tekrar kontrol edin.'); }
                },
                icon: const Icon(Icons.logout), label: const Text('Çıkış kaydet'),
              ),
          ]),
        )),
      );
    } catch (_) {
      if (mounted) _message('Üyelik veya giriş bilgisi alınamadı.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
    _loadMembers();
  }

  @override
  Widget build(BuildContext context) {
    final members = _filtered;
    return AdaptiveRoleScaffold(
      appBar: AppBar(
        title: const Row(children: [Icon(Icons.bolt, color: AppTheme.lime), SizedBox(width: 8), Expanded(child: Text('Resepsiyon', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800)))]),
        actions: [
          
          IconButton(onPressed: _loading ? null : _loadMembers, icon: const Icon(Icons.refresh), tooltip: 'Yenile'),
          IconButton(onPressed: () => signOutWithPush(_client), icon: const Icon(Icons.logout), tooltip: 'Çıkış yap'),
        ],
      ),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(18, 8, 18, 2), child: Row(children: [
          Expanded(child: Text('Üye işlemleri', style: Theme.of(context).textTheme.headlineSmall)),
          const Icon(Icons.badge_outlined, color: AppTheme.orange),
        ])),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search, color: AppTheme.lime),
              hintText: 'Üye adı veya telefonla ara',
              filled: true,
              fillColor: AppTheme.panel,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusControl), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusControl), borderSide: const BorderSide(color: AppTheme.surfaceBorder)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusControl), borderSide: const BorderSide(color: AppTheme.lime)),
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(20, 2, 20, 12), child: Row(children: [
          const Icon(Icons.people_alt_outlined, color: AppTheme.lime, size: 19),
          const SizedBox(width: 8),
          const Expanded(child: Text('ÜYE KAYITLARI', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1, fontSize: 11))),
          Text('${members.length} sonuç', style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
        ])),
        if (_loading) const LinearProgressIndicator(),
        if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Text(_error!)),
        Expanded(child: members.isEmpty
          ? Center(child: Text(_loading ? 'Üyeler yükleniyor…' : 'Eşleşen üye bulunamadı.'))
          : ListView.separated(
              itemCount: members.length,
              separatorBuilder: (_, __) => const SizedBox(height: 7),
              itemBuilder: (context, index) {
                final member = members[index];
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(color: AppTheme.panel, borderRadius: BorderRadius.circular(AppTheme.radiusCard), border: Border.all(color: AppTheme.surfaceBorder)),
                  child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
                  leading: ProfileAvatar(userId: member['id'].toString()),
                  title: Text(member['full_name'] as String? ?? 'İsimsiz üye'),
                  subtitle: Text(member['phone'] as String? ?? 'Telefon yok'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _loading ? null : () => _showMember(member),
                ));
              },
            )),
      ]),
        currentIndex: 0,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.people), selectedIcon: Icon(Icons.people), label: 'Üyeler'),
          NavigationDestination(icon: Icon(Icons.fact_check), selectedIcon: Icon(Icons.fact_check), label: 'Dersler'),
          NavigationDestination(icon: Icon(Icons.analytics), selectedIcon: Icon(Icons.analytics), label: 'Raporlar'),
          NavigationDestination(icon: Icon(Icons.calendar_month), label: 'Takvim'),
        ],
        onSelected: (index) {
          final page = index == 1 ? const GroupAttendanceScreen()
            : index == 2 ? const OperationsReportsScreen()
            : index == 3 ? const OwnerStaffCalendarScreen(ownerControls: false) : null;
          if (page != null) Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
        },
    );
  }
}
