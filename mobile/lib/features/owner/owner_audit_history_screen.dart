import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/dated_activity_list.dart';

class OwnerAuditHistoryScreen extends StatefulWidget {
  const OwnerAuditHistoryScreen({super.key, this.loadRecords});

  final Future<List<Map<String, dynamic>>> Function()? loadRecords;

  @override
  State<OwnerAuditHistoryScreen> createState() =>
      _OwnerAuditHistoryScreenState();
}

enum _Category {
  membership('Üyelik', Icons.card_membership_outlined),
  staff('Personel', Icons.person_outline),
  announcement('Duyuru', Icons.campaign_outlined),
  other('Diğer', Icons.more_horiz);

  const _Category(this.label, this.icon);
  final String label;
  final IconData icon;

  static _Category fromResource(Object? resource) => switch (resource) {
        'membership' || 'freeze_request' || 'membership_package' => membership,
        'profile' || 'staff_applications' || 'staff_shifts' => staff,
        'announcements' => announcement,
        _ => other,
      };

  String describe(Object? action) {
    final subject = this == other ? 'Kayıt' : label;
    return switch (action) {
      'insert' || 'create' => '$subject oluşturuldu',
      'update' => '$subject güncellendi',
      'delete' => '$subject silindi',
      'staff_role_granted' ||
      'review_approved' ||
      'approve' =>
        '$subject onaylandı',
      'staff_role_revoked' => 'Yetki kaldırıldı',
      'review_rejected' || 'reject' => '$subject reddedildi',
      'terminate' || 'cancel' => '$subject sonlandırıldı',
      _ => 'İşlem kaydedildi',
    };
  }
}

class _OwnerAuditHistoryScreenState extends State<OwnerAuditHistoryScreen> {
  late Future<List<Map<String, dynamic>>> _records;
  _Category? _filter;

  @override
  void initState() {
    super.initState();
    _records = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final loader = widget.loadRecords;
    if (loader != null) return loader();
    final db = Supabase.instance.client;
    final rows = await db
        .from('audit_log')
        .select('id,actor_id,action,resource_type,created_at')
        .order('created_at', ascending: false)
        .limit(200)
        .timeout(const Duration(seconds: 15));
    final ids =
        rows.map((row) => row['actor_id']).whereType<String>().toSet().toList();
    final profiles = ids.isEmpty
        ? <Map<String, dynamic>>[]
        : await db
            .from('profiles')
            .select('id,full_name')
            .inFilter('id', ids)
            .timeout(const Duration(seconds: 15));
    final names = {
      for (final profile in profiles) profile['id']: profile['full_name']
    };
    return rows
        .map((row) => {...row, 'actor_name': names[row['actor_id']]})
        .toList();
  }

  void _refresh() => setState(() => _records = _load());

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(
            'İşlem geçmişi',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          actions: [
            IconButton(
              tooltip: 'Yenile',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _records,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: TextButton(
                  onPressed: _refresh,
                  child: const Text('Kayıtları yeniden yükle'),
                ),
              );
            }

            final groups = activityByDay((snapshot.data ?? []).where((row) =>
                _filter == null ||
                _filter == _Category.fromResource(row['resource_type'])));
            final now = DateTime.now();
            return ListView(
              padding: EdgeInsets.fromLTRB(
                  16, 8, 16, 24 + MediaQuery.paddingOf(context).bottom),
              children: [
                const Text('Son 200 kayıt. Bu kayıtlar değiştirilemez.'),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  children: [
                    ActivityFilterChip(
                      label: 'Tümü',
                      selected: _filter == null,
                      onSelected: () => setState(() => _filter = null),
                    ),
                    for (final category in _Category.values)
                      ActivityFilterChip(
                        label: category.label,
                        selected: _filter == category,
                        onSelected: () => setState(() => _filter = category),
                      ),
                  ],
                ),
                if (groups.isEmpty) ...[
                  const SizedBox(height: 16),
                  const Card(
                    child: ListTile(
                        title: Text('Bu kategoride kayıt bulunmuyor.')),
                  ),
                ],
                for (final entry in groups.entries)
                  ActivityDayCard(
                    label: activityDayLabel(entry.key, now),
                    rows: [for (final row in entry.value) _AuditRow(row: row)],
                  ),
              ],
            );
          },
        ),
      );
}

class _AuditRow extends StatelessWidget {
  const _AuditRow({required this.row});

  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final category = _Category.fromResource(row['resource_type']);
    final action = row['action'];
    final time = activityTime(row['created_at']);
    final name = row['actor_name'] as String? ?? 'Sistem / eski hesap';
    final dateLabel = time == null
        ? 'Tarih yok'
        : MaterialLocalizations.of(context).formatTimeOfDay(
            TimeOfDay.fromDateTime(time),
            alwaysUse24HourFormat: true,
          );
    return Padding(
      padding: const EdgeInsets.all(13),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppTheme.panelRaised,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              action == 'staff_role_revoked'
                  ? Icons.person_remove_outlined
                  : category.icon,
              color: AppTheme.accent,
              size: 21,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  category.describe(action),
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  category == _Category.other
                      ? '${category.label} · $name'
                      : name,
                  style: const TextStyle(color: AppTheme.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(dateLabel,
              style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
        ],
      ),
    );
  }
}
