import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

String notificationCategory(Object? type) {
  final event = type?.toString() ?? '';
  if (event.startsWith('membership')) return 'Üyelik';
  if (event.contains('appointment') || event.startsWith('class_')) return 'Randevular';
  if (event.contains('program') || event.contains('plan')) return 'Programlar';
  if (event.contains('message')) return 'Mesajlar';
  if (event.contains('announcement') || event.contains('event')) return 'Duyurular';
  return 'Diğer';
}

class NotificationInboxScreen extends StatefulWidget {
  const NotificationInboxScreen({super.key});

  @override
  State<NotificationInboxScreen> createState() => _NotificationInboxScreenState();
}

class _NotificationInboxScreenState extends State<NotificationInboxScreen> {
  final _client = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _notifications;
  String? _busyId;
  String _category = 'Tümü';
  bool _unreadOnly = false;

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

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Bildirimler'),
      actions: [
        IconButton(
          tooltip: 'Yenile',
          onPressed: () => setState(_load),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _notifications,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Bildirimler yüklenemedi.'),
            TextButton(onPressed: () => setState(_load), child: const Text('Tekrar dene')),
          ]));
        }
        final allRows = snapshot.data ?? [];
        final rows = allRows.where((row) => (!_unreadOnly || row['read_at'] == null) && (_category == 'Tümü' || notificationCategory(row['event_type']) == _category)).toList();
        final unread = allRows.where((row) => row['read_at'] == null).length;
        return RefreshIndicator(
          onRefresh: () async { setState(_load); try { await _notifications; } catch (_) {} },
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(12),
            itemCount: rows.isEmpty ? 2 : rows.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) return Padding(padding: const EdgeInsets.only(bottom: 12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$unread okunmamış bildirim', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                FilterChip(label: const Text('Sadece okunmamış'), selected: _unreadOnly, onSelected: (value) => setState(() => _unreadOnly = value)),
                Wrap(spacing: 6, runSpacing: 4, children: [for (final category in ['Tümü', 'Üyelik', 'Randevular', 'Programlar', 'Mesajlar', 'Duyurular', 'Diğer']) ChoiceChip(label: Text(category), selected: _category == category, onSelected: (_) => setState(() => _category = category))]),
              ]));
              if (rows.isEmpty) return const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Bu filtrede bildirim bulunmuyor.')));
              final row = rows[index - 1];
              final read = row['read_at'] != null;
              final id = row['id'] as String;
              return Card(
                child: ListTile(
                  leading: Icon(
                    read ? Icons.notifications_none : Icons.notifications_active,
                    color: read ? null : Theme.of(context).colorScheme.secondary,
                  ),
                  title: Text(
                    row['title'] as String? ?? 'Bildirim',
                    style: TextStyle(fontWeight: read ? FontWeight.normal : FontWeight.bold),
                  ),
                  subtitle: Text('${row['body'] ?? ''}\n${notificationCategory(row['event_type'])} • ${_date(row['created_at'])}'),
                  isThreeLine: true,
                  trailing: read
                      ? const Icon(Icons.check, size: 18)
                      : _busyId == id
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.circle, size: 9),
                  onTap: read || _busyId != null ? null : () => _markRead(id),
                ),
              );
            },
          ),
        );
      },
    ),
  );
}
