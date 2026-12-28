import 'package:flutter/material.dart';
import 'pt_messaging_screen.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../../core/services/firebase_startup.dart';
import '../../core/services/push_device_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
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

  Widget _section(String label, List<Map<String, dynamic>> rows) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Flexible(
              child: Text(label,
                  style: const TextStyle(
                    color: AppTheme.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .6,
                  )),
            ),
            const SizedBox(width: 8),
            const Expanded(child: Divider(color: AppTheme.line)),
            const SizedBox(width: 8),
            Text('${rows.length} kayıt',
                style: const TextStyle(
                  color: AppTheme.muted,
                  fontSize: 11,
                )),
          ]),
          const SizedBox(height: 8),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _NotificationCard(
                row: row,
                onOpen: _busy || row['event_type'] != 'pt_message'
                    ? null
                    : () => _openMessage(
                        row['id'] as String, row['read_at'] != null),
                onRead: _busy || row['read_at'] != null
                    ? null
                    : () => _markRead([row['id'] as String]),
              ),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: mix4AppBar(
          title: 'Bildirimler',
          eyebrow: 'H2H FITNESS',
          icon: Icons.notifications_none_rounded,
          actions: [
            IconButton.filledTonal(
                tooltip: 'Bildirim ayarları',
                onPressed: _permissions,
                icon: const Icon(Icons.settings_outlined)),
            IconButton.filledTonal(
                tooltip: 'Yenile',
                onPressed: _busy ? null : _refresh,
                icon: const Icon(Icons.refresh_rounded)),
            const SizedBox(width: 6),
          ],
        ),
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.topLeft,
              radius: 1,
              colors: [AppTheme.panelRaised, AppTheme.canvas],
            ),
          ),
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _notifications,
            builder: (context, snapshot) {
              if (!snapshot.hasData &&
                  snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                    child: TextButton.icon(
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Bildirimler yüklenemedi. Tekrar dene.'),
                ));
              }
              final rows = snapshot.data ?? [];
              final unread = [
                for (final row in rows)
                  if (row['read_at'] == null) row['id'] as String,
              ];
              final now = DateTime.now();
              final today = <Map<String, dynamic>>[];
              final earlier = <Map<String, dynamic>>[];
              for (final row in rows.where(_filter.matches)) {
                final date = _notificationDate(row['created_at']);
                (DateUtils.isSameDay(date, now) ? today : earlier).add(row);
              }
              return RefreshIndicator(
                onRefresh: () async {
                  if (!_busy) await _refresh();
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                  children: [
                    Row(children: [
                      const Icon(Icons.circle, size: 7, color: AppTheme.lime),
                      const SizedBox(width: 8),
                      const Expanded(
                          child: Text('SON 100 KAYIT',
                              style: TextStyle(
                                color: AppTheme.muted,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.15,
                              ))),
                      Mix4Badge(label: '${unread.length} YENİ'),
                    ]),
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text('Bildirimler',
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(fontWeight: FontWeight.w800)),
                        OutlinedButton.icon(
                          onPressed: _busy || unread.isEmpty
                              ? null
                              : () => _markRead(unread),
                          icon: const Icon(Icons.done_all, size: 16),
                          label: const Text('Tümünü Okundu Say'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    const Text(
                        'Okunmamış bildirimleri takip et ve tek dokunuşla okundu işaretle.',
                        style: TextStyle(color: AppTheme.muted, height: 1.4)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final filter in _NotificationFilter.values)
                          ChoiceChip(
                            label: Text(filter.label),
                            selected: filter == _filter,
                            showCheckmark: false,
                            selectedColor: AppTheme.lime.withValues(alpha: .14),
                            backgroundColor: AppTheme.panel,
                            side: BorderSide(
                                color: filter == _filter
                                    ? AppTheme.lime.withValues(alpha: .45)
                                    : AppTheme.line),
                            labelStyle: TextStyle(
                                color: filter == _filter
                                    ? AppTheme.lime
                                    : AppTheme.muted),
                            onSelected: (_) => setState(() => _filter = filter),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (today.isNotEmpty) _section('BUGÜN', today),
                    if (earlier.isNotEmpty)
                      _section('ÖNCEKİ BİLDİRİMLER', earlier),
                    if (today.isEmpty && earlier.isEmpty)
                      Mix4EmptyState(
                        icon: Icons.notifications_none_rounded,
                        title: rows.isEmpty
                            ? 'Henüz bildirim yok'
                            : 'Bu filtrede bildirim yok',
                        message: rows.isEmpty
                            ? 'Yeni bildirimler geldiğinde burada görünecek.'
                            : 'Diğer bildirimleri görmek için filtreyi değiştir.',
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      );
}

DateTime? _notificationDate(Object? value) =>
    DateTime.tryParse(value?.toString() ?? '')?.toLocal();

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.row, this.onOpen, this.onRead});

  final Map<String, dynamic> row;
  final VoidCallback? onOpen;
  final VoidCallback? onRead;

  @override
  Widget build(BuildContext context) {
    final read = row['read_at'] != null;
    final type = row['event_type'];
    final category = _isMessage(type)
        ? 'MESAJ'
        : _isAppointment(type)
            ? 'RANDEVU'
            : 'BİLDİRİM';
    final date = _notificationDate(row['created_at']);
    final local = MaterialLocalizations.of(context);
    final tone = read ? AppTheme.muted : AppTheme.lime;
    final body = row['body']?.toString();
    return Card(
      margin: EdgeInsets.zero,
      color: AppTheme.panel,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
            color: read ? AppTheme.line : AppTheme.lime.withValues(alpha: .38)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen ?? onRead,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Mix4IconBadge(
              icon: read
                  ? Icons.notifications_none_rounded
                  : Icons.notifications_active_rounded,
              color: tone,
              size: 42,
            ),
            const SizedBox(width: 10),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                        child: Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Mix4Badge(label: category, color: tone),
                        if (!read)
                          const Text('Yeni',
                              style: TextStyle(
                                  color: AppTheme.muted, fontSize: 11)),
                      ],
                    )),
                    if (read)
                      const Icon(Icons.check_rounded,
                          color: AppTheme.lime,
                          size: 16,
                          semanticLabel: 'Okundu')
                    else
                      const Padding(
                        padding: EdgeInsets.only(top: 5, left: 4),
                        child: Icon(Icons.circle,
                            size: 10,
                            color: AppTheme.lime,
                            semanticLabel: 'Okunmamış'),
                      ),
                  ]),
                  const SizedBox(height: 7),
                  Text(row['title']?.toString() ?? 'Bildirim',
                      style: TextStyle(
                        fontWeight: read ? FontWeight.w600 : FontWeight.w800,
                        fontSize: 15,
                      )),
                  if (body != null && body.isNotEmpty)
                    Text(body,
                        style: const TextStyle(
                            color: AppTheme.muted, height: 1.4)),
                  if (!read) const Divider(height: 16, color: AppTheme.line),
                  if (read) const SizedBox(height: 7),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    children: [
                      if (date != null)
                        Text(
                            '${local.formatCompactDate(date)} ${local.formatTimeOfDay(TimeOfDay.fromDateTime(date), alwaysUse24HourFormat: true)}',
                            style: const TextStyle(
                                color: AppTheme.muted, fontSize: 11)),
                      if (!read)
                        TextButton(
                          onPressed: onRead,
                          child: const Text('Okundu işaretle →'),
                        ),
                    ],
                  ),
                ])),
          ]),
        ),
      ),
    );
  }
}
