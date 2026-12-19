import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/notifications/push_service.dart';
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

class _NotificationInboxScreenState extends State<NotificationInboxScreen> with WidgetsBindingObserver {
  final _client = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _notifications;
  String? _busyId;
  String _category = 'Tümü';
  bool _unreadOnly = false;
  RealtimeChannel? _channel;
  Timer? _refreshTimer;
  Timer? _debounce;
  String? _recipient;
  bool _foreground = true;
  bool _pushEnabled = false, _pushBusy = false, _pushLoaded = false;
  bool? _pushRegistered;

  Future<void> _loadPush() async {
    final uid = _recipient;
    if (uid == null) return;
    final enabled = await PushService.instance.enabled(uid);
    final registered = enabled ? await PushService.instance.registered(uid) : false;
    if (mounted && _client.auth.currentUser?.id == uid) {
      setState(() {
        _pushEnabled = enabled;
        _pushRegistered = registered;
        _pushLoaded = true;
      });
    }
  }

  Future<void> _togglePush({bool retry = false}) async {
    if (_pushBusy) return;
    setState(() => _pushBusy = true);
    try {
      if (_pushEnabled && !retry) {
        await PushService.instance.disable();
      } else if (!await PushService.instance.enable()) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bildirim kaydı tamamlanamadı. Telefon iznini ve bağlantıyı kontrol edin.')));
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cihaz bildirimi ayarlanamadı. Tekrar deneyin.')));
    } finally {
      try {
        await _loadPush();
      } finally {
        if (mounted) setState(() => _pushBusy = false);
      }
    }
  }

  Widget _pushSettings() {
    final configured = PushService.instance.configured;
    final status = !configured
        ? 'Bu uygulama sürümünde cihaz bildirimi kullanılamıyor.'
        : !_pushLoaded
            ? 'Cihaz durumu kontrol ediliyor…'
            : !_pushEnabled
                ? 'Bu cihazda bildirimleri açın. Telefon izni tek başına yeterli değildir.'
                : _pushRegistered == true
                    ? 'Bu cihaz sunucuya kayıtlı.'
                    : _pushRegistered == false
                        ? 'Cihaz kaydı eksik. Yeniden bağlanın.'
                        : 'Cihaz kaydı doğrulanamadı. Yeniden deneyin.';
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SwitchListTile(
          title: const Text('Kilit ekranı bildirimleri'),
          subtitle: Text(status),
          value: _pushEnabled,
          onChanged: !configured || !_pushLoaded || _pushBusy ? null : (_) => _togglePush(),
        ),
        if (configured && _pushLoaded && _pushEnabled && _pushRegistered != true)
          TextButton(
            onPressed: _pushBusy ? null : () => _togglePush(retry: true),
            child: const Text('Cihazı yeniden bağla'),
          ),
      ]),
    );
  }

  void _refresh() {
    if (!mounted || !_foreground || _client.auth.currentUser?.id != _recipient) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted && _foreground && _client.auth.currentUser?.id == _recipient) setState(_load);
    });
  }

  void _startPolling() {
    _refreshTimer?.cancel();
    if (_foreground) _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) => _refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _startPolling();
    if (_foreground) { _refresh(); if (!_pushBusy) unawaited(_loadPush()); }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    _debounce?.cancel();
    final channel = _channel;
    if (channel != null) unawaited(_client.removeChannel(channel));
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _recipient = _client.auth.currentUser?.id;
    _loadPush();
    WidgetsBinding.instance.addObserver(this);
    _load();
    final recipient = _recipient;
    if (recipient != null) {
      final filter = PostgresChangeFilter(type: PostgresChangeFilterType.eq,
        column: 'recipient_id', value: recipient);
      _channel = _client.channel('notification-inbox:$recipient:${identityHashCode(this)}')
          .onPostgresChanges(event: PostgresChangeEvent.insert, schema: 'public',
            table: 'notification_outbox', filter: filter, callback: (_) => _refresh())
          .onPostgresChanges(event: PostgresChangeEvent.update, schema: 'public',
            table: 'notification_outbox', filter: filter, callback: (_) => _refresh())
          .subscribe();
      _startPolling();
    }
  }

  void _load() {
    final user = _client.auth.currentUser;
    if (user == null || user.id != _recipient) {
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
    body: Column(children: [
      if (_client.auth.currentUser?.id == _recipient && _recipient != null) _pushSettings(),
      Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
      future: _notifications,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done && !snapshot.hasData) {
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
    )),
    ]),
  );
}

/// Foreground notification indicator; never renders another account's data.
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});
  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> with WidgetsBindingObserver {
  final _client = Supabase.instance.client;
  RealtimeChannel? _channel;
  int _unread = 0;
  bool _foreground = true;
  String? _recipient;
  Timer? _timer;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _recipient = _client.auth.currentUser?.id;
    final recipient = _recipient;
    if (recipient == null) return;
    final filter = PostgresChangeFilter(type: PostgresChangeFilterType.eq,
      column: 'recipient_id', value: recipient);
    _channel = _client.channel('notification-bell:$recipient:${identityHashCode(this)}')
      .onPostgresChanges(event: PostgresChangeEvent.insert, schema: 'public',
        table: 'notification_outbox', filter: filter, callback: (_) {
          if (!mounted || !_foreground || _client.auth.currentUser?.id != recipient) return;
          _refresh();
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            const SnackBar(content: Text('Yeni bildirimin var.')));
        })
      .onPostgresChanges(event: PostgresChangeEvent.update, schema: 'public',
        table: 'notification_outbox', filter: filter, callback: (_) => _refresh())
      .subscribe();
    _refresh();
    _startTimer();
  }

  Future<void> _refresh() async {
    final recipient = _recipient;
    if (!mounted || !_foreground || recipient == null || _client.auth.currentUser?.id != recipient) return;
    final request = ++_request;
    try {
      final rows = await _client.from('notification_outbox').select('id')
        .eq('recipient_id', recipient).isFilter('read_at', null).limit(100);
      if (mounted && request == _request && _client.auth.currentUser?.id == recipient) {
        setState(() => _unread = rows.length);
      }
    } catch (_) { /* Existing unread count remains available. */ }
  }

  void _startTimer() {
    _timer?.cancel();
    if (_foreground && _recipient != null) {
      _timer = Timer.periodic(const Duration(seconds: 30), (_) => _refresh());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _startTimer();
    if (_foreground) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    final channel = _channel;
    if (channel != null) unawaited(_client.removeChannel(channel));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = _client.auth.currentUser?.id == _recipient ? _unread : 0;
    return IconButton(
      tooltip: count == 0 ? 'Bildirimler' : 'Bildirimler, ${count == 100 ? '99 üzeri' : count} okunmamış',
      icon: Badge(label: Text(count >= 100 ? '99+' : '$count'),
        isLabelVisible: count > 0, child: const Icon(Icons.notifications_outlined)),
      onPressed: () async {
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationInboxScreen()));
        if (mounted) _refresh();
      },
    );
  }
}
