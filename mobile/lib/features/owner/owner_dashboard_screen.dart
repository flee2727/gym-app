import '../../core/notifications/push_service.dart';
import 'package:flutter/material.dart';
import '../../core/widgets/profile_avatar.dart';
import '../../core/widgets/settled_dialog.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/premium_widgets.dart';
import '../../core/widgets/adaptive_role_scaffold.dart';
import 'owner_membership_screen.dart';
import '../staff/weekly_service_plan_screen.dart';
import '../staff/pt_program_editor_screen.dart';
import 'owner_staff_management_screen.dart';
import 'owner_operations_screen.dart';
import '../member/member_notifications_screen.dart';
import 'owner_ai_assistant_screen.dart';
import 'owner_audit_history_screen.dart';
import 'owner_staff_calendar_screen.dart';
import '../staff/member_shared_activity_screen.dart';
import '../staff/pt_member_progress_screen.dart';
import '../community/community_hub_screen.dart';

class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({super.key});
  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  late Future<List<Map<String, dynamic>>> _members;
  late Future<int?> _occupancy;
  int _desktopIndex = 0;

  @override
  void initState() {
    super.initState();
    _members = _loadMembers().timeout(const Duration(seconds: 15));
    _occupancy = _loadOccupancy().timeout(const Duration(seconds: 15));
    _observeLoads();
  }

  Future<List<Map<String, dynamic>>> _loadMembers() async {
    final client = Supabase.instance.client;
    final profiles = await client.from('profiles')
      .select('id,full_name,phone,role')
      .eq('role', 'member')
      .order('full_name');
    final profileRows = List<Map<String, dynamic>>.from(profiles);
    if (profileRows.isEmpty) return [];
    final ids = profileRows.map((row) => row['id'] as String).toList();
    final membershipRows = await client.from('memberships')
      .select('id,member_id,starts_at,ends_at,status')
      .inFilter('member_id', ids)
      .order('starts_at', ascending: false);
    final latestByMember = <String, Map<String, dynamic>>{};
    for (final row in membershipRows) {
      final memberId = row['member_id'] as String;
      latestByMember.putIfAbsent(memberId, () => Map<String, dynamic>.from(row));
    }
    return profileRows.map((profile) => {
      ...profile,
      'membership': latestByMember[profile['id']],
    }).toList();
  }

  Future<int?> _loadOccupancy() async {
    final value = await Supabase.instance.client.rpc('get_gym_occupancy');
    return value as int?;
  }

  void _observeLoads() {
    _members.then<void>((_) {}, onError:(Object _,StackTrace __) {});
    _occupancy.then<void>((_) {}, onError:(Object _,StackTrace __) {});
  }
  void _refresh() => setState(() { _members = _loadMembers().timeout(const Duration(seconds: 15)); _occupancy = _loadOccupancy().timeout(const Duration(seconds: 15)); _observeLoads(); });


  Future<void> _showMemberActions(Map<String, dynamic> member) async {
    final membership = member['membership'] as Map<String, dynamic>?;
    final name = member['full_name'] as String? ?? 'Üye';
    final status = membership == null
        ? 'Üyelik kaydı yok'
        : (membership['status'] == 'active' ? 'Aktif üyelik' : 'Aktif olmayan üyelik');
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text('${member['phone'] ?? 'Telefon bilgisi yok'} • $status',
                  style: Theme.of(sheetContext).textTheme.bodySmall),
              if (membership != null) ...[
                const SizedBox(height: 8),
                Text('Başlangıç: ${_dateLabel(membership['starts_at'])}'),
                Text('Bitiş: ${_dateLabel(membership['ends_at'])}'),
              ],
              const Divider(height: 24),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.card_membership),
                title: const Text('Üyelik işlemlerini aç'),
                subtitle: const Text('Paket tanımla ve üyelik geçmişini yönet'),
                onTap: () => Navigator.pop(sheetContext, 'membership'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.assignment_outlined),
                title: const Text('Antrenman programı ata'),
                subtitle: const Text('Haftanın günlerine göre program düzenle'),
                onTap: () => Navigator.pop(sheetContext, 'workout'),
              ),
              ListTile(leading:const Icon(Icons.directions_walk),title:const Text('Paylaşılan sağlık aktiviteleri'),onTap:()=>Navigator.pop(sheetContext,'activity')),
              ListTile(leading:const Icon(Icons.fact_check_outlined),title:const Text('İzinli ölçüm kayıtları'),onTap:()=>Navigator.pop(sheetContext,'measurements')),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_view_week),
                title: const Text('Aylık program ata'),
                subtitle: const Text('Aylık randevu planı'),
                onTap: () => Navigator.pop(sheetContext, 'weekly'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.pause_circle_outline),
                title: const Text('Dondurma talebi oluştur'),
                subtitle: const Text('Bu üye adına incelemeye gönder'),
                onTap: () => Navigator.pop(sheetContext, 'freeze'),
              ),
              if (membership != null && membership['status'] == 'active')
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.block, color: AppTheme.danger),
                  title: const Text('Üyeliği sonlandır', style: TextStyle(color: AppTheme.danger)),
                  subtitle: const Text('İşlem onayından sonra üyelik kapatılır'),
                  onTap: () => Navigator.pop(sheetContext, 'end'),
                ),
            ],
          ),
        )),
      ),
    );

    if (!mounted) return;
    if (action == 'membership') {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OwnerMembershipScreen()));
      if (mounted) _refresh();
    } else if (action == 'activity') {
      await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>MemberSharedActivityScreen(memberId:member['id'] as String,memberName:name)));
    } else if (action == 'measurements') {
      await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>PtMemberProgressScreen(memberId:member['id'] as String,memberName:name)));
    } else if (action == 'workout') {
      final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => PtProgramEditorScreen(
        memberId: member['id'] as String, memberName: name,
      )));
      if (mounted && changed == true) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Program danışana atandı.')));
      }
    } else if (action == 'weekly') {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => WeeklyServicePlanScreen(
        memberId: member['id'] as String, memberName: name, canEdit: true,
      )));
    } else if (action == 'freeze') {
      await _createFreezeRequest(member);
    } else if (action == 'end' && membership != null) {
      final confirmed = await showSettledDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Üyeliği sonlandır?'),
          content: Text('$name adlı üyenin aktif üyeliği sonlandırılacak. Bu işlem geri alınamaz.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Vazgeç')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Sonlandır'),
            ),
          ],
        ),
      );
      if (confirmed == true) await _endMembership(membership['id'] as String);
    }
  }

  String _dateLabel(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return '—';
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  Future<void> _endMembership(String id) async {
    try {
      await Supabase.instance.client.rpc('owner_end_membership', params: {'target_membership': id});
      if (mounted) {
        _refresh();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Üyelik sonlandırıldı.')));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Üyelik sonlandırılamadı: $error')),
      );
    }
  }

  Future<void> _createFreezeRequest(Map<String, dynamic> member) async {
    DateTime start = DateTime.now().add(const Duration(days: 1));
    DateTime end = start.add(const Duration(days: 6));
    final reason = TextEditingController();
    final ok = await showSettledDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          title: Text('${member['full_name'] ?? 'Üye'} için dondurma talebi'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Başlangıç tarihi'),
              subtitle: Text(_dateLabel(start)),
              onTap: () async {
                final date = await showDatePicker(
                  context: dialogContext,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                  initialDate: start,
                );
                if (date != null) setDialog(() { start = date; if (end.isBefore(start)) end = start; });
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Bitiş tarihi'),
              subtitle: Text(_dateLabel(end)),
              onTap: () async {
                final date = await showDatePicker(
                  context: dialogContext,
                  firstDate: start,
                  lastDate: DateTime.now().add(const Duration(days: 730)),
                  initialDate: end.isBefore(start) ? start : end,
                );
                if (date != null) setDialog(() => end = date);
              },
            ),
            TextField(controller: reason, maxLines: 2, decoration: const InputDecoration(labelText: 'Açıklama (isteğe bağlı)')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Talep oluştur')),
          ],
        ),
      ),
    );
    if (ok == true) {
      try {
        await Supabase.instance.client.rpc('owner_create_freeze_request', params: {
          'p_target_member': member['id'],
          'p_starts_on': start.toIso8601String().substring(0, 10),
          'p_ends_on': end.toIso8601String().substring(0, 10),
          'p_request_reason': reason.text.trim(),
        });
        if (mounted) {
          _refresh();
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dondurma talebi oluşturuldu. İşlemler bölümünden onaylayabilirsin.')));
        }
      } catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Dondurma talebi oluşturulamadı: $error')),
        );
      }
    }
    reason.dispose();
  }

  Widget _overviewStat(String label, String value, IconData icon) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: AppTheme.lime, size: 19),
        const SizedBox(height: 8),
        Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
        Text(label, style: const TextStyle(color: AppTheme.muted, fontSize: 11)),
      ]),
    ),
  );

  Widget _quickAction(BuildContext context, IconData icon, String title, String subtitle, Widget page) => Card(
    child: ListTile(
      leading: CircleAvatar(backgroundColor: AppTheme.lime.withValues(alpha: .12), child: Icon(icon, color: AppTheme.lime)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page)),
    ),
  );

  Widget? _desktopPage(int index) => switch(index) {
    1 => const OwnerMembershipScreen(),
    2 => const OwnerOperationsScreen(),
    3 => const OwnerStaffManagementScreen(),
    4 => const OwnerStaffCalendarScreen(),
    5 => const OwnerAuditHistoryScreen(),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final desktop = MediaQuery.sizeOf(context).width >= 900;
    return AdaptiveRoleScaffold(
    appBar: AppBar(
      title: const Row(children: [Icon(Icons.bolt, color: AppTheme.lime), SizedBox(width: 8), Expanded(child: Text('H2H YÖNETİM', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .8)))]),
      actions: [
        const NotificationBell(),
        IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh), tooltip: 'Yenile'),
        IconButton(onPressed: () => signOutWithPush(Supabase.instance.client),
          icon: const Icon(Icons.logout), tooltip: 'Çıkış yap'),
      ],
    ),
    body: (desktop ? _desktopPage(_desktopIndex) : null) ?? FutureBuilder<List<Map<String, dynamic>>>(
      future: _members,
      builder: (context, snapshot) {
        final membersReady = snapshot.connectionState == ConnectionState.done && !snapshot.hasError;
        final members = membersReady ? snapshot.data ?? <Map<String, dynamic>>[] : <Map<String, dynamic>>[];
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
          children: [

            const GymEditorialBanner(title: 'Salon yönetimi', subtitle: 'Üyelikler ve salon operasyonları', imageAsset: 'assets/branding/salon_interior_user.webp'),
            const SizedBox(height: 18),
            FutureBuilder<int?>(
              future: _occupancy,
              builder: (context, occupancy) => Card(
                child: ListTile(
                  leading: const Icon(Icons.groups_2_outlined, color: AppTheme.white, size: 24),
                  title: const Text('Anlık salon doluluğu'),
                  subtitle: Text(occupancy.hasError ? 'Doluluğa şu an ulaşılamıyor.' : occupancy.data == null ? 'Salon kapasitesi tanımlanmamış.' : 'Kapasitenin ${occupancy.data}%’i dolu'),
                  trailing: occupancy.connectionState == ConnectionState.waiting
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(occupancy.data == null ? '—' : '${occupancy.data}%', style: Theme.of(context).textTheme.headlineSmall),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppTheme.panelRaised,
                  child: Icon(Icons.auto_awesome, color: AppTheme.lime),
                ),
                title: const Text('Yönetim AI asistanı'),
                subtitle: const Text('Dersler, katılım, vardiyalar ve salon doluluğu'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const OwnerAiAssistantScreen()),
                ),
              ),
            ),
            const SizedBox(height: 22),
            const PremiumSectionTitle('Üyelik özeti'),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _overviewStat('Toplam üye', membersReady ? '${members.length}' : '—', Icons.groups_outlined)),
              const SizedBox(width: 8),
              Expanded(child: _overviewStat('Aktif üyelik', membersReady ? '${members.where((m) {
                final membership = m['membership'] as Map<String, dynamic>?;
                if (membership == null || membership['status'] != 'active') return false;
                final start = DateTime.tryParse(membership['starts_at']?.toString() ?? '');
                final end = DateTime.tryParse(membership['ends_at']?.toString() ?? '');
                final now = DateTime.now();
                return (start == null || !start.isAfter(now)) && (end == null || end.isAfter(now));
              }).length}' : '—', Icons.verified_outlined)),
              const SizedBox(width: 8),
              Expanded(child: _overviewStat('İşlem bekleyen', membersReady ? '${members.where((m) => m['membership'] == null || (m['membership'] as Map<String, dynamic>)['status'] != 'active').length}' : '—', Icons.pending_actions_outlined)),
            ]),
            const SizedBox(height: 20),
            Text('Yönetim kısayolları', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            _quickAction(context, Icons.people_alt_outlined, 'Üyelik ve paketler', 'Üye listesi, paket ve üyelik işlemleri', const OwnerMembershipScreen()),
            _quickAction(context, Icons.badge_outlined, 'Personel ve PT takibi', 'Salon durumu, danışan atamaları ve personel', const OwnerStaffManagementScreen()),
            _quickAction(context, Icons.event_outlined, 'Salon etkinlikleri', 'Etkinlik oluşturma ve katılım yönetimi', const CommunityHubScreen()),
            _quickAction(context, Icons.tune, 'Salon işlemleri', 'Yoklama, talepler ve operasyon raporları', const OwnerOperationsScreen()),
            _quickAction(context, Icons.history, 'İşlem geçmişi', 'Yönetim işlemlerini ve tarihlerini incele', const OwnerAuditHistoryScreen()),
            _quickAction(context, Icons.calendar_month, 'Personel takvimi', 'Vardiya, izin, ders ve randevuları birlikte gör', const OwnerStaffCalendarScreen()),

            const SizedBox(height: 10),
            if (!membersReady) Card(child: ListTile(
              title: Text(snapshot.hasError ? 'Üye listesi yüklenemedi.' : 'Üye listesi yükleniyor…'),
              trailing: snapshot.hasError ? IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)) : const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            )),
            if (membersReady) Card(
              child: ExpansionTile(
                leading: const Icon(Icons.groups_outlined),
                title: const Text('Üye listesini görüntüle'),
                subtitle: Text('${members.length} kayıtlı üye'),
                children: members.map((member) {
                  final membership = member['membership'] as Map<String, dynamic>?;
                  final start = membership == null ? null : DateTime.tryParse(membership['starts_at'] as String);
                  final end = membership == null ? null : DateTime.tryParse(membership['ends_at'] as String);
                  final now = DateTime.now();
                  final remaining = end?.difference(now).inDays;
                  final status = membership == null ? 'Üyelik yok' :
                    (membership['status'] != 'active' ? 'Pasif' :
                      (start != null && start.isAfter(now) ? 'Başlangıç bekliyor' :
                        (end == null || end.isBefore(now) ? 'Süresi dolmuş' : '$remaining gün kaldı')));
                  return ListTile(
                    leading: ProfileAvatar(userId: member['id'].toString()),
                    title: Text(member['full_name'] as String? ?? 'İsimsiz üye'),
                    subtitle: Text('${member['phone'] ?? 'Telefon yok'} • $status'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _showMemberActions(member),
                  );
                }).toList(),
              ),
            ),
          ],
        );
      },
    ),
      currentIndex: desktop ? _desktopIndex : 0,
      destinations: [
        NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Genel'),
        NavigationDestination(icon: Icon(Icons.card_membership), selectedIcon: Icon(Icons.card_membership), label: 'Üyelikler'),
        NavigationDestination(icon: Icon(Icons.tune), selectedIcon: Icon(Icons.tune), label: 'İşlemler'),
        const NavigationDestination(icon: Icon(Icons.groups), selectedIcon: Icon(Icons.groups), label: 'Personel'),
        if(desktop) const NavigationDestination(icon:Icon(Icons.calendar_month),label:'Takvim'),
        if(desktop) const NavigationDestination(icon:Icon(Icons.history),label:'İşlem geçmişi'),
      ],
      onSelected: (index) {
        if(desktop) {setState(()=>_desktopIndex=index); if(index==0)_refresh(); return;}
        final page = _desktopPage(index);
        if (page != null) Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
      },
  );
  }
}
