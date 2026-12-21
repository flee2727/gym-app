import 'owner_staff_calendar_screen.dart';
import 'owner_audit_history_screen.dart';
import 'owner_ai_assistant_screen.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/membership_selection.dart';
import '../auth/auth_repository.dart';
import '../member/member_notifications_screen.dart';
import 'owner_operations_screen.dart';

class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({super.key, this.loadMembers, this.loadOccupancy, this.pages});
  final Future<List<Map<String, dynamic>>> Function()? loadMembers;
  final Future<int?> Function()? loadOccupancy;
  final List<Widget>? pages;
  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  late Future<List<Map<String, dynamic>>> _members;
  late Future<int?> _occupancy;
  final _openedSections = <int>{0};
  int _section = 0;

  static const _sections = [
    (label: 'Genel', icon: Icons.dashboard_outlined),
    (label: 'Operasyon', icon: Icons.admin_panel_settings_outlined),
    (label: 'Takvim', icon: Icons.calendar_month_outlined),
    (label: 'Geçmiş', icon: Icons.history_rounded),
    (label: 'Asistan', icon: Icons.auto_awesome_outlined),
  ];

  void _selectSection(int index) => setState(() {
        _openedSections.add(index);
        _section = index;
      });


  @override
  void initState() {
    super.initState();
    _members = widget.loadMembers?.call() ?? _loadMembers();
    _occupancy = widget.loadOccupancy?.call() ?? _loadOccupancy();
  }

  Future<List<Map<String, dynamic>>> _loadMembers() async {
    final client = Supabase.instance.client;
    final profiles = await client
        .from('profiles')
        .select('id,full_name,phone,role')
        .eq('role', 'member')
        .order('full_name');
    final profileRows = List<Map<String, dynamic>>.from(profiles);
    if (profileRows.isEmpty) return [];
    final ids = profileRows.map((row) => row['id'] as String).toList();
    final membershipRows = await client
        .from('memberships')
        .select('member_id,starts_at,ends_at,status')
        .inFilter('member_id', ids)
        .order('ends_at', ascending: false);
    final rowsByMember = <String, List<Map<String, dynamic>>>{};
    for (final row in membershipRows) {
      final memberId = row['member_id'] as String;
      (rowsByMember[memberId] ??= <Map<String, dynamic>>[])
          .add(Map<String, dynamic>.from(row));
    }
    return profileRows.map((profile) {
      final rows = rowsByMember[profile['id']] ?? const <Map<String, dynamic>>[];
      return {
        ...profile,
        'membership': selectPreferredMembership(rows),
      };
    }).toList();
  }

  Future<int?> _loadOccupancy() async {
    final value = await Supabase.instance.client.rpc('get_gym_occupancy');
    return value as int?;
  }

  void _refresh() => setState(() {
        _members = _loadMembers();
        _occupancy = _loadOccupancy();
      });

  @override
  Widget build(BuildContext context) {
    final pages = widget.pages ?? <Widget>[
      _buildOverview(context),
      const OwnerOperationsScreen(),
      const OwnerStaffCalendarScreen(),
      const OwnerAuditHistoryScreen(),
      const OwnerAiAssistantScreen(),
    ];

    return DefaultTabController(
      length: _sections.length,
      child: Scaffold(
        body: IndexedStack(
          index: _section,
          children: [
            for (var index = 0; index < pages.length; index++)
              if (_openedSections.contains(index))
                TickerMode(key: ValueKey(index), enabled: _section == index, child: pages[index])
              else
                const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: Material(
          color: AppTheme.panel,
          child: SafeArea(
            top: false,
            child: TabBar(
              isScrollable: false,
              labelPadding: EdgeInsets.zero,
              labelStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
              unselectedLabelStyle: const TextStyle(fontSize: 10),
              labelColor: AppTheme.lime,
              unselectedLabelColor: AppTheme.muted,
              indicatorColor: AppTheme.lime,
              indicatorSize: TabBarIndicatorSize.tab,
              onTap: _selectSection,
              tabs: [
                for (final entry in _sections)
                  Tab(
                    height: 48 + 24 * MediaQuery.textScalerOf(context).scale(1),
                    icon: Icon(entry.icon, size: 20),
                    child: Text(entry.label, maxLines: 2, textAlign: TextAlign.center),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOverview(BuildContext context) => Scaffold(
        appBar: AppBar(
          titleSpacing: 18,
          title: const _OwnerBrand(),
          actions: [
            IconButton(
              tooltip: 'Bildirimler',
              icon: const Icon(Icons.notifications_none_rounded),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const NotificationInboxScreen()),
              ),
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_horiz_rounded),
              onSelected: (value) {
                if (value == 'refresh') _refresh();
                if (value == 'logout') AuthRepository(Supabase.instance.client).signOut();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'refresh', child: Text('Yenile')),
                PopupMenuItem(value: 'logout', child: Text('Çıkış yap')),
              ],
            ),
          ],
        ),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _members,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Üye listesi yüklenemedi. Yetkileri kontrol et.'),
                ),
              );
            }
            final members = snapshot.data ?? [];
            final now = DateTime.now();
            final active = members.where((member) {
              final membership = member['membership'] as Map<String, dynamic>?;
              return _isActive(membership, now);
            }).length;
            final expiring = members.where((member) {
              final membership = member['membership'] as Map<String, dynamic>?;
              if (!_isActive(membership, now)) return false;
              final end = DateTime.tryParse(membership?['ends_at'] as String? ?? '');
              return end != null && end.difference(now).inDays <= 7;
            }).length;

            return RefreshIndicator(
              onRefresh: () async => _refresh(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
                children: [
                  Row(
                    children: [
                      const _LiveDot(),
                      const SizedBox(width: 7),
                      Text(
                        'CANLI · ${now.day} ${const [
                          'OCAK','ŞUBAT','MART','NİSAN','MAYIS','HAZİRAN',
                          'TEMMUZ','AĞUSTOS','EYLÜL','EKİM','KASIM','ARALIK'
                        ][now.month - 1]}',
                        style: const TextStyle(
                          color: AppTheme.muted,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('Operasyon', style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 4),
                  const Text(
                    'Bugünün nabzı.',
                    style: TextStyle(color: AppTheme.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 18),
                  FutureBuilder<int?>(
                    future: _occupancy,
                    builder: (context, occupancy) {
                      final percent = occupancy.data;
                      return GridView.count(
                        crossAxisCount: 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 1.0 / MediaQuery.textScalerOf(context).scale(1),
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        children: [
                          _KpiCard(label: 'Toplam üye', value: '${members.length}', hint: 'Kayıtlı hesap', icon: Icons.people_alt_outlined),
                          _KpiCard(label: 'Aktif üye', value: '$active', hint: 'Devam eden üyelik', accent: AppTheme.lime, icon: Icons.verified_user_outlined),
                          _KpiCard(
                            icon: Icons.groups_2_outlined,
                            label: 'Salon doluluğu',
                            value: percent == null ? '—' : '%$percent',
                            hint: occupancy.hasError ? 'Şu an ulaşılamıyor' : 'Anlık durum',
                            accent: AppTheme.blue,
                          ),
                          _KpiCard(
                            icon: Icons.event_busy_outlined,
                            label: 'Süresi yaklaşan',
                            value: '$expiring',
                            hint: '7 gün içinde',
                            accent: expiring > 0 ? const Color(0xFFFFB84D) : null,
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF1A2A3A), Color(0xFF121B29)],
                      ),
                      border: Border.all(color: AppTheme.blue.withValues(alpha: 0.22)),
                    ),
                    child: FutureBuilder<int?>(
                      future: _occupancy,
                      builder: (context, occupancy) {
                        final percent = (occupancy.data ?? 0).clamp(0, 100);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const _SoftIcon(icon: Icons.groups_2_outlined, color: AppTheme.blue),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Text(
                                    'SALON DOLULUĞU',
                                    style: TextStyle(
                                      color: AppTheme.blue,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.4,
                                    ),
                                  ),
                                ),
                                Text(
                                  occupancy.hasError ? 'Veri yok' : '%$percent',
                                  style: const TextStyle(
                                    fontFamily: AppTheme.displayFont,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 13),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                minHeight: 7,
                                value: percent / 100,
                                backgroundColor: const Color(0x1AFFFFFF),
                                valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.blue),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              occupancy.data == null
                                  ? 'Kapasite bilgisi şu an kullanılamıyor.'
                                  : 'Kapasitenin %$percent’i dolu.',
                              style: const TextStyle(color: AppTheme.muted, fontSize: 10),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Expanded(
                        child: Text('Üye yönetimi', style: Theme.of(context).textTheme.titleLarge),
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
                  const SizedBox(height: 10),
                  if (members.isEmpty)
                    const _EmptyCard(message: 'Henüz üye bulunmuyor.')
                  else
                    ...members.map((member) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _MemberCard(member: member, now: now),
                        )),
                ],
              ),
            );
          },
        ),
      );

  bool _isActive(Map<String, dynamic>? membership, DateTime now) {
    if (membership == null || membership['status'] != 'active') return false;
    final start = DateTime.tryParse(membership['starts_at'] as String? ?? '');
    final end = DateTime.tryParse(membership['ends_at'] as String? ?? '');
    if (end == null || end.isBefore(now)) return false;
    if (start != null && start.isAfter(now)) return false;
    return true;
  }
}

class _OwnerBrand extends StatelessWidget {
  const _OwnerBrand();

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
              boxShadow: [
                BoxShadow(
                  color: AppTheme.lime.withValues(alpha: 0.16),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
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
          const Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'H2H OWNER',
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppTheme.displayFont,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
              Text(
                'YÖNETİM',
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppTheme.muted,
                  fontSize: 7,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.8,
                ),
              ),
            ],
          )),
        ],
      );
}

class _LiveDot extends StatelessWidget {
  const _LiveDot();

  @override
  Widget build(BuildContext context) => Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(
          color: AppTheme.lime,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(color: AppTheme.lime.withValues(alpha: 0.35), blurRadius: 8),
          ],
        ),
      );
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.label, required this.value, required this.hint, required this.icon, this.accent});
  final String label;
  final String value;
  final String hint;
  final IconData icon;
  final Color? accent;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.panel,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label.toUpperCase(),
              style: const TextStyle(
                color: AppTheme.muted,
                fontSize: 7.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
              ),
            ),
            Expanded(
              child: Center(child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (accent ?? AppTheme.blue).withValues(alpha: .1),
                  shape: BoxShape.circle,
                  border: Border.all(color: (accent ?? AppTheme.blue).withValues(alpha: .22)),
                ),
                child: Icon(icon, size: 26, color: accent ?? AppTheme.blue),
              )),
            ),
            Text(
              value,
              style: TextStyle(
                fontFamily: AppTheme.displayFont,
                fontSize: 27,
                height: 1,
                fontWeight: FontWeight.w700,
                letterSpacing: -1.0,
                color: accent ?? AppTheme.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(hint, style: const TextStyle(color: AppTheme.muted, fontSize: 8.5)),
          ],
        ),
      );
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({required this.member, required this.now});
  final Map<String, dynamic> member;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final membership = member['membership'] as Map<String, dynamic>?;
    final status = _status(membership, now);
    final name = member['full_name'] as String? ?? 'İsimsiz üye';
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppTheme.panel,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppTheme.line),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: status.color.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Text(
              _initials(name),
              style: TextStyle(
                color: status.color,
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
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: status.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: status.color.withValues(alpha: 0.22)),
            ),
            child: Text(
              status.label,
              style: TextStyle(
                color: status.color,
                fontSize: 7.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  _Status _status(Map<String, dynamic>? membership, DateTime now) {
    if (membership == null) return const _Status('ÜYELİK YOK', AppTheme.muted);
    final status = membership['status'] as String?;
    final start = DateTime.tryParse(membership['starts_at'] as String? ?? '');
    final end = DateTime.tryParse(membership['ends_at'] as String? ?? '');
    if (status != 'active') return const _Status('PASİF', AppTheme.muted);
    if (start != null && start.isAfter(now)) return const _Status('BAŞLANGIÇ BEKLİYOR', AppTheme.blue);
    if (end == null || end.isBefore(now)) return const _Status('SÜRESİ DOLMUŞ', Color(0xFFFF6B6B));
    final remaining = end.difference(now).inDays;
    if (remaining <= 7) return _Status('$remaining GÜN', const Color(0xFFFFB84D));
    return _Status('$remaining GÜN', AppTheme.lime);
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) return 'Ü';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'.toUpperCase();
  }
}

class _Status {
  const _Status(this.label, this.color);
  final String label;
  final Color color;
}

class _SoftIcon extends StatelessWidget {
  const _SoftIcon({required this.icon, required this.color});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.20)),
        ),
        child: Icon(icon, color: color, size: 18),
      );
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.panel,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.line),
        ),
        child: Text(message, style: const TextStyle(color: AppTheme.muted, fontSize: 11)),
      );
}
