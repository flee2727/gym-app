import 'package:flutter/material.dart';
import 'pt_messaging_screen.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../../core/services/firebase_startup.dart';
import '../../core/services/push_device_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/mix4_ui.dart';

class NotificationInboxScreen extends StatefulWidget {
  const NotificationInboxScreen({super.key});

  @override
  State<NotificationInboxScreen> createState() => _NotificationInboxScreenState();
}

class _NotificationInboxScreenState extends State<NotificationInboxScreen> {
  final _client = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _notifications;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final user = _client.auth.currentUser;
    if (user == null) {
      _notifications = Future.value([]);
      return;
    }
    _notifications = _client.from('notification_outbox')
        .select('id,event_type,title,body,created_at,read_at')
        .eq('recipient_id', user.id)
        .lte('scheduled_at', DateTime.now().toUtc().toIso8601String())
        .order('created_at', ascending: false)
        .limit(100)
        .then((rows) => List<Map<String, dynamic>>.from(rows));
  }

  String _date(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return '';
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _markRead(String id) async {
    setState(() => _busyId = id);
    try {
      await _client.rpc('member_mark_notification_read', params: {'target_notification': id});
      if (mounted) setState(_load);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bildirim okundu olarak işaretlenemedi.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _openMessage(String id, bool read) async {
    setState(() => _busyId = id);
    try {
      if (await openPtMessageNotification(Navigator.of(context), _client, id)) {
        if (mounted && !read) await _markRead(id);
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
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _permissions() async {
    if (!FirebaseStartup.isReady) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Firebase henüz hazır değil.')));
      return;
    }
    final settings = await FirebaseMessaging.instance.getNotificationSettings();
    if (!mounted) return;
    await showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Bildirim izinleri'),
      content: Text('İzin: ${settings.authorizationStatus.name}\nSes: ${settings.sound.name}\nSes ve titreşimi telefonun Ayarlar > Bildirimler bölümünden yönetebilirsin.'),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Kapat')), TextButton(onPressed: () async {
        Navigator.pop(dialogContext);
        await FirebaseStartup.requestNotificationPermission();
        await PushDeviceService.instance.sync();
      }, child: const Text('İzin iste'))],
    ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: mix4AppBar(
      title: 'Bildirimler',
      eyebrow: 'H2H FITNESS',
      icon: Icons.notifications_none_rounded,
      actions: [
        IconButton(tooltip: 'Bildirim ayarları', onPressed: _permissions, icon: const Icon(Icons.settings_outlined)),
        IconButton(tooltip: 'Yenile', onPressed: () => setState(_load), icon: const Icon(Icons.refresh_rounded)),
      ],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _notifications,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Mix4EmptyState(icon: Icons.cloud_off_rounded, title: 'Bildirimler yüklenemedi', message: 'Bağlantını kontrol edip yeniden dene.');
        }
        final rows = snapshot.data ?? [];
        if (rows.isEmpty) {
          return const Mix4EmptyState(icon: Icons.notifications_none_rounded, title: 'Henüz bildirim yok', message: 'Yeni bildirimler geldiğinde burada görünecek.');
        }
        final unread = rows.where((row) => row['read_at'] == null).length;
        return Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
            child: Mix4PageHeader(
              eyebrow: 'SON 100 KAYIT',
              title: 'Bildirimler',
              subtitle: 'Okunmamış bildirimleri takip et ve tek dokunuşla okundu işaretle.',
              trailing: Mix4Badge(label: '$unread YENİ'),
            ),
          ),
          Expanded(child: RefreshIndicator(
          onRefresh: () async => setState(_load),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            itemCount: rows.length,
            separatorBuilder: (_, __) => const SizedBox(height: 6),
            itemBuilder: (context, index) {
              final row = rows[index];
              final read = row['read_at'] != null;
              final id = row['id'] as String;
              return Card(
                child: ListTile(
                  leading: Mix4IconBadge(
                    icon: read ? Icons.notifications_none_rounded : Icons.notifications_active_rounded,
                    color: read ? AppTheme.muted : AppTheme.lime,
                  ),
                  title: Text(
                    row['title'] as String? ?? 'Bildirim',
                    style: TextStyle(fontWeight: read ? FontWeight.normal : FontWeight.bold),
                  ),
                  subtitle: Text('${row['body'] ?? ''}\n${_date(row['created_at'])}'),
                  isThreeLine: true,
                  trailing: read
                      ? const Icon(Icons.check, size: 18)
                      : _busyId == id
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.circle, size: 9),
                  onTap: _busyId != null ? null : row['event_type'] == 'pt_message'
                      ? () => _openMessage(id, read)
                      : read ? null : () => _markRead(id),
                ),
              );
            },
          ),
        )),
        ]);
      },
    ),
  );
}
