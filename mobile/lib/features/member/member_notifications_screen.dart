import '../../core/widgets/app_motion.dart';
import 'package:flutter/material.dart';
import 'pt_messaging_screen.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../../core/services/firebase_startup.dart';
import '../../core/services/push_device_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/dated_activity_list.dart';
import '../../core/widgets/mix4_ui.dart';

class NotificationInboxScreen extends StatefulWidget {
  const NotificationInboxScreen({
    super.key,
    this.loadNotifications,
    this.markNotificationRead,
  });

  final Future<List<Map<String, dynamic>>> Function()? loadNotifications;
  final Future<void> Function(String)? markNotificationRead;

  @override
  State<NotificationInboxScreen> createState() =>
      _NotificationInboxScreenState();
}

enum _NotificationFilter {
  all('Tümü'),
  unread('Okunmamış'),
  messages('Mesajlar'),
  appointments('Randevular');

  const _NotificationFilter(this.label);
  final String label;

  bool matches(Map<String, dynamic> row) => switch (this) {
        all => true,
        unread => row['read_at'] == null,
        messages => _isMessage(row['event_type']),
        appointments => _isAppointment(row['event_type']),
      };
}

bool _isMessage(Object? event) =>
    event == 'pt_message' || event == 'community_message';

bool _isAppointment(Object? event) => const {
      'pt_appointment_request',
      'pt_appointment_status',
      'class_booking',
    }.contains(event);

class _NotificationInboxScreenState extends State<NotificationInboxScreen> {
  SupabaseClient get _client => Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _notifications;
  _NotificationFilter _filter = _NotificationFilter.all;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _notifications = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final load = widget.loadNotifications;
    if (load != null) return load();
    final user = _client.auth.currentUser;
    if (user == null) return [];
    return _client
        .from('notification_outbox')
        .select('id,event_type,title,body,created_at,read_at')
        .eq('recipient_id', user.id)
        .lte('scheduled_at', DateTime.now().toUtc().toIso8601String())
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(100);
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    final pending = _load();
    setState(() {
      _notifications = pending;
    });
    try {
      await pending;
    } catch (_) {
      // The inbox displays the load error and its retry action.
    }
  }

  Future<void> _saveRead(String id) async {
    final mark = widget.markNotificationRead;
    if (mark != null) return mark(id);
    await _client.rpc('member_mark_notification_read',
        params: {'target_notification': id});
  }

  Future<void> _markRead(List<String> ids) async {
    if (_busy || ids.isEmpty) return;
    setState(() => _busy = true);
    var failures = 0;
    try {
      for (var offset = 0; mounted && offset < ids.length; offset += 8) {
        await Future.wait(ids.skip(offset).take(8).map((id) async {
          try {
            await _saveRead(id);
          } catch (_) {
            failures++;
          }
        }));
      }
      if (!mounted) return;
      await _refresh();
      if (mounted && failures > 0) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('$failures bildirim okundu olarak işaretlenemedi.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openMessage(String id, bool read) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (await openPtMessageNotification(Navigator.of(context), _client, id)) {
        if (mounted && !read) {
          try {
            await _saveRead(id);
          } catch (_) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('Bildirim okundu olarak işaretlenemedi.'),
              ));
            }
          }
          await _refresh();
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bu sohbete artık erişilemiyor.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sohbet açılamadı. Tekrar dene.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _permissions() async {
    if (!FirebaseStartup.isReady) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Firebase henüz hazır değil.')));
      return;
    }
    final settings = await FirebaseMessaging.instance.getNotificationSettings();
    if (!mounted) return;
    await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
              title: const Text('Bildirim izinleri'),
              content: Text(
                  'İzin: ${settings.authorizationStatus.name}\nSes: ${settings.sound.name}\nSes ve titreşimi telefonun Ayarlar > Bildirimler bölümünden yönetebilirsin.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('Kapat')),
                TextButton(
                    onPressed: () async {
                      Navigator.pop(dialogContext);
                      await FirebaseStartup.requestNotificationPermission();
                      await PushDeviceService.instance.sync();
                    },
                    child: const Text('İzin iste'))
              ],
            ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          titleSpacing: 12,
          title: Text(
            'Bildirimler',
            style: Theme.of(context).textTheme.headlineMedium,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            IconButton(
              tooltip: 'Bildirim ayarları',
              onPressed: _permissions,
              icon: const Icon(Icons.settings_outlined),
            ),
            IconButton(
              tooltip: 'Yenile',
              onPressed: _busy ? null : _refresh,
              icon: const Icon(Icons.refresh_rounded),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _notifications,
          builder: (context, snapshot) {
            if (!snapshot.hasData &&
                snapshot.connectionState != ConnectionState.done) {
              return const MotionSkeleton(label: 'Bildirimler yükleniyor', rows: 4);
            }
            if (snapshot.hasError) {
              return Center(
                child: TextButton.icon(
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Bildirimler yüklenemedi. Tekrar dene.'),
                ),
              );
            }
            final rows = snapshot.data ?? [];
            final unread = [
              for (final row in rows)
                if (row['read_at'] == null) row['id'] as String,
            ];
            final groups = activityByDay(rows.where(_filter.matches));
            final now = DateTime.now();
            return RefreshIndicator(
              onRefresh: () async {
                if (!_busy) await _refresh();
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                    16, 8, 16, 24 + MediaQuery.paddingOf(context).bottom),
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text('Son 100 bildirim'),
                      Mix4Badge(label: '${unread.length} YENİ'),
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _busy || unread.isEmpty
                          ? null
                          : () => _markRead(unread),
                      icon: const Icon(Icons.done_all, size: 16),
                      label: const Text('Tümünü Okundu Say'),
                    ),
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 2,
                    children: [
                      for (final filter in _NotificationFilter.values)
                        ActivityFilterChip(
                          label: filter.label,
                          selected: filter == _filter,
                          onSelected: () => setState(() => _filter = filter),
                        ),
                    ],
                  ),
                  for (final group in groups.entries)
                    ActivityDayCard(
                      label: activityDayLabel(group.key, now),
                      rows: [
                        for (final row in group.value)
                          _NotificationRow(
                            row: row,
                            onOpen: _busy || row['event_type'] != 'pt_message'
                                ? null
                                : () => _openMessage(row['id'] as String,
                                    row['read_at'] != null),
                            onRead: _busy || row['read_at'] != null
                                ? null
                                : () => _markRead([row['id'] as String]),
                          ),
                      ],
                    ),
                  if (groups.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Mix4EmptyState(
                        icon: Icons.notifications_none_rounded,
                        title: rows.isEmpty
                            ? 'Henüz bildirim yok'
                            : 'Bu filtrede bildirim yok',
                        message: rows.isEmpty
                            ? 'Yeni bildirimler geldiğinde burada görünecek.'
                            : 'Diğer bildirimleri görmek için filtreyi değiştir.',
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      );
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.row, this.onOpen, this.onRead});

  final Map<String, dynamic> row;
  final VoidCallback? onOpen;
  final VoidCallback? onRead;

  @override
  Widget build(BuildContext context) {
    final read = row['read_at'] != null;
    final event = row['event_type'];
    final icon = _isMessage(event)
        ? Icons.chat_bubble_outline_rounded
        : _isAppointment(event)
            ? Icons.event_outlined
            : Icons.notifications_none_rounded;
    final time = activityTime(row['created_at']);
    final body = row['body']?.toString();

    return InkWell(
      onTap: onOpen ?? onRead,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 13, 13, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppTheme.panelRaised,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: AppTheme.accent, size: 21),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row['title']?.toString() ?? 'Bildirim',
                    style: TextStyle(
                      fontWeight: read ? FontWeight.w700 : FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  if (body != null && body.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      body,
                      style:
                          const TextStyle(color: AppTheme.muted, fontSize: 12),
                    ),
                  ],
                  if (!read)
                    TextButton(
                      onPressed: onRead,
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      child: const Text('Okundu işaretle →'),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (time != null)
                  Text(
                    MaterialLocalizations.of(context).formatTimeOfDay(
                      TimeOfDay.fromDateTime(time),
                      alwaysUse24HourFormat: true,
                    ),
                    style: const TextStyle(color: AppTheme.muted, fontSize: 11),
                  ),
                const SizedBox(height: 4),
                Icon(
                  read ? Icons.check_rounded : Icons.circle,
                  color: AppTheme.accent,
                  size: read ? 16 : 8,
                  semanticLabel: read ? 'Okundu' : 'Okunmamış',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
