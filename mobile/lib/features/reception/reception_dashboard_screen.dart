import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/membership_selection.dart';
import '../auth/auth_repository.dart';
import '../member/member_notifications_screen.dart';
import '../owner/operations_reports_screen.dart';
import '../staff/group_attendance_screen.dart';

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
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await _client
          .from('profiles')
          .select('id,full_name,phone')
          .eq('role', 'member')
          .order('full_name')
          .limit(500);
      if (mounted) setState(() => _members = List<Map<String, dynamic>>.from(rows));
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Üye listesi yüklenemedi. Resepsiyon erişim izinlerini kontrol edin.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> get _filtered {
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return _members;
    return _members
        .where((m) =>
            (m['full_name'] as String? ?? '').toLowerCase().contains(q) ||
            (m['phone'] as String? ?? '').toLowerCase().contains(q))
        .toList();
  }

  Future<Map<String, dynamic>> _membership(String memberId) async {
    final rows = await _client
        .from('memberships')
        .select('id,status,starts_at,ends_at,membership_packages(name)')
        .eq('member_id', memberId)
        .order('ends_at', ascending: false);
    final selected = selectPreferredMembership(List<Map<String, dynamic>>.from(rows));
    return selected == null ? <String, dynamic>{} : Map<String, dynamic>.from(selected);
  }

  Future<Map<String, dynamic>?> _openCheckin(String memberId) async {
    final rows = await _client
        .from('checkins')
        .select('id,checked_in_at')
        .eq('member_id', memberId)
        .isFilter('checked_out_at', null)
        .order('checked_in_at', ascending: false)
        .limit(1);
    return rows.isEmpty ? null : Map<String, dynamic>.from(rows.first);
  }

  Future<Map<String, dynamic>?> _activeFreeze(String memberId) async {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final rows = await _client
        .from('freeze_requests')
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
      final membership = results[0]!;
      final checkin = results[1];
      final freeze = results[2];
      if (!mounted) return;
      final valid = _hasValidMembership(membership);
      final frozen = freeze != null;
      final statusColor = frozen
          ? const Color(0xFFFFB84D)
          : valid
              ? AppTheme.lime
              : const Color(0xFFFF6B6B);
      final statusTitle = frozen
          ? 'Üyelik şu anda dondurulmuş'
          : valid
              ? 'Üyelik aktif'
              : 'Geçerli aktif üyelik bulunamadı';
      final statusDetail = frozen
          ? 'Dondurma: ${freeze['starts_on']} – ${freeze['ends_on']}'
          : membership.isEmpty
              ? 'Üyelik kaydı yok'
              : 'Bitiş: ${_shortDate(membership['ends_at'])}';
      final packageName =
          (membership['membership_packages'] as Map?)?['name'] as String?;

      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) => SafeArea(
          child: Container(
            margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            decoration: BoxDecoration(
              color: AppTheme.panel,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: AppTheme.line),
              boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 36, offset: Offset(0, 18))],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.line,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 25,
                      backgroundColor: statusColor.withValues(alpha: 0.14),
                      child: Text(
                        _initials(member['full_name'] as String? ?? 'Üye'),
                        style: TextStyle(color: statusColor, fontWeight: FontWeight.w900, fontSize: 13),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            member['full_name'] as String? ?? 'Üye',
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 19),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            member['phone'] as String? ?? 'Telefon kayıtlı değil',
                            style: const TextStyle(color: AppTheme.muted, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: statusColor.withValues(alpha: 0.22)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        frozen
                            ? Icons.pause_circle_outline_rounded
                            : valid
                                ? Icons.verified_rounded
                                : Icons.warning_amber_rounded,
                        color: statusColor,
                        size: 28,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              statusTitle,
                              style: TextStyle(color: statusColor, fontWeight: FontWeight.w800, fontSize: 12),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              statusDetail,
                              style: const TextStyle(color: AppTheme.muted, fontSize: 10),
                            ),
                            if (packageName != null && packageName.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                packageName,
                                style: const TextStyle(color: AppTheme.ink, fontSize: 10, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (checkin != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.blue.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppTheme.blue.withValues(alpha: 0.22)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.login_rounded, color: AppTheme.blue, size: 24),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Şu anda salonda',
                                style: TextStyle(color: AppTheme.blue, fontWeight: FontWeight.w800, fontSize: 12),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Giriş: ${_shortDateTime(checkin['checked_in_at'])}',
                                style: const TextStyle(color: AppTheme.muted, fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (checkin == null)
                  FilledButton.icon(
                    onPressed: !valid || frozen
                        ? null
                        : () async {
                            try {
                              await _client.rpc('reception_checkin', params: {'target_member': id});
                              if (sheetContext.mounted) Navigator.pop(sheetContext);
                              if (mounted) _message('Giriş kaydedildi.');
                            } catch (_) {
                              if (mounted) _message('Giriş kaydedilemedi. Tekrar kontrol edin.');
                            }
                          },
                    icon: const Icon(Icons.login_rounded),
                    label: const Text('Giriş kaydet'),
                  )
                else
                  FilledButton.icon(
                    onPressed: () async {
                      try {
                        await _client.rpc('reception_checkout', params: {'target_checkin': checkin['id']});
                        if (sheetContext.mounted) Navigator.pop(sheetContext);
                        if (mounted) _message('Çıkış kaydedildi.');
                      } catch (_) {
                        if (mounted) _message('Çıkış kaydedilemedi. Tekrar kontrol edin.');
                      }
                    },
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('Çıkış kaydet'),
                  ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: const Text('Kapat'),
                ),
              ],
            ),
          ),
        ),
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

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) return 'Ü';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'.toUpperCase();
  }

  String _shortDate(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return '—';
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  String _shortDateTime(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return '—';
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')} · ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final members = _filtered;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 18,
        title: const _ReceptionBrand(),
        actions: [
          IconButton(
            tooltip: 'Bildirimler',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const NotificationInboxScreen()),
            ),
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          IconButton(
            tooltip: 'Grup dersi katılımı',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const GroupAttendanceScreen()),
            ),
            icon: const Icon(Icons.fact_check_outlined),
          ),
          IconButton(
            tooltip: 'Günlük raporlar',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const OperationsReportsScreen()),
            ),
            icon: const Icon(Icons.analytics_outlined),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_horiz_rounded),
            onSelected: (value) {
              if (value == 'refresh') _loadMembers();
              if (value == 'logout') AuthRepository(_client).signOut();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'refresh', child: Text('Yenile')),
              PopupMenuItem(value: 'logout', child: Text('Çıkış yap')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: AppTheme.lime,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(color: AppTheme.lime.withValues(alpha: 0.35), blurRadius: 8),
                        ],
                      ),
                    ),
                    const SizedBox(width: 7),
                    const Text(
                      'CANLI · RESEPSİYON',
                      style: TextStyle(
                        color: AppTheme.muted,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text('Üye girişi', style: Theme.of(context).textTheme.headlineMedium),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppTheme.lime.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AppTheme.lime.withValues(alpha: 0.22)),
                      ),
                      child: Text(
                        '${members.length} ÜYE',
                        style: const TextStyle(
                          color: AppTheme.lime,
                          fontWeight: FontWeight.w900,
                          fontSize: 8.5,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Üye ara, üyelik durumunu kontrol et ve giriş/çıkış kaydet.',
                  style: TextStyle(color: AppTheme.muted, fontSize: 11.5),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded),
                    hintText: 'Üye adı veya telefonla ara',
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Temizle',
                            onPressed: () => setState(_search.clear),
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 11)),
            ),
          const SizedBox(height: 6),
          Expanded(
            child: members.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.person_search_outlined, color: AppTheme.muted, size: 42),
                          const SizedBox(height: 12),
                          Text(
                            _loading ? 'Üyeler yükleniyor…' : 'Eşleşen üye bulunamadı.',
                            style: const TextStyle(color: AppTheme.muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                    itemCount: members.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final member = members[index];
                      final name = member['full_name'] as String? ?? 'İsimsiz üye';
                      return Material(
                        color: AppTheme.panel,
                        borderRadius: BorderRadius.circular(17),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(17),
                          onTap: _loading ? null : () => _showMember(member),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(17),
                              border: Border.all(color: AppTheme.line),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: AppTheme.lime.withValues(alpha: 0.11),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    _initials(name),
                                    style: const TextStyle(
                                      color: AppTheme.lime,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        member['phone'] as String? ?? 'Telefon yok',
                                        style: const TextStyle(color: AppTheme.muted, fontSize: 9.5),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.chevron_right_rounded, color: AppTheme.muted, size: 20),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _ReceptionBrand extends StatelessWidget {
  const _ReceptionBrand();

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppTheme.lime,
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: const Text(
              'H2H',
              style: TextStyle(
                fontFamily: AppTheme.displayFont,
                color: AppTheme.navy,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
              ),
            ),
          ),
          const SizedBox(width: 10),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'H2H RESEPSİYON',
                style: TextStyle(
                  fontFamily: AppTheme.displayFont,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
              Text(
                'ÖN CEPHE',
                style: TextStyle(
                  color: AppTheme.muted,
                  fontSize: 7,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.8,
                ),
              ),
            ],
          ),
        ],
      );
}
