import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/mix4_ui.dart';
import 'chat_order.dart';

// A receipt can finish after its conversation route has already closed.
final _readReceipts = StreamController<String>.broadcast();

bool isMissingPtChatFunction(Object error) =>
    error is PostgrestException &&
    (error.code == 'PGRST202' || error.code == '42883');

Future<bool> openPtStudentConversation(
  NavigatorState navigator,
  SupabaseClient client,
  String memberId,
  String memberName,
) async {
  final ptId = client.auth.currentUser?.id;
  if (ptId == null) return false;
  final available = await client.rpc<bool>('pt_chat_is_available', params: {
    'target_pt': ptId,
    'target_member': memberId,
  });
  if (!available || !navigator.mounted || client.auth.currentUser?.id != ptId)
    return false;
  await _openThread(navigator,
      {'pt_id': ptId, 'member_id': memberId, 'peer_name': memberName});
  return true;
}

Future<bool> openPtMessageNotification(
  NavigatorState navigator,
  SupabaseClient client,
  String notificationId,
) async {
  final userId = client.auth.currentUser?.id;
  if (userId == null) return false;
  final thread = await client.rpc(
    'resolve_pt_chat_notification',
    params: {'target_notification': notificationId},
  ).maybeSingle();
  if (thread == null ||
      !navigator.mounted ||
      client.auth.currentUser?.id != userId) {
    return false;
  }
  await _openThread(navigator, thread);
  return true;
}

Future<void> _openThread(
  NavigatorState navigator,
  Map<String, dynamic> thread,
) =>
    navigator.push<void>(
      MaterialPageRoute(
        builder: (_) => _PtConversationScreen(
          ptId: thread['pt_id'] as String,
          memberId: thread['member_id'] as String,
          peerName: thread['peer_name'] as String? ?? 'Sohbet',
        ),
      ),
    );

class PtMessagingScreen extends StatefulWidget {
  const PtMessagingScreen({super.key});

  @override
  State<PtMessagingScreen> createState() => _PtMessagingScreenState();
}

class _PtMessagingScreenState extends State<PtMessagingScreen>
    with WidgetsBindingObserver {
  final _client = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _threads;
  RealtimeChannel? _channel;
  Timer? _refreshTimer;
  StreamSubscription<String>? _receiptSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _threads = _load();
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    _receiptSubscription = _readReceipts.stream.listen((readerId) {
      if (mounted && readerId == _client.auth.currentUser?.id) _refresh();
    });
    var channel = _client.channel('pt-inbox:$uid');
    for (final column in ['pt_id', 'member_id']) {
      channel = channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'pt_member_messages',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: column,
          value: uid,
        ),
        callback: (_) {
          _refreshTimer?.cancel();
          _refreshTimer = Timer(const Duration(milliseconds: 180), () {
            if (mounted) _refresh();
          });
        },
      );
    }
    _channel = channel.subscribe((status, _) {
      if (mounted && status == RealtimeSubscribeStatus.subscribed) _refresh();
    });
  }

  Future<List<Map<String, dynamic>>> _load() async {
    if (_client.auth.currentUser == null) return [];
    final rows = await _client.rpc('get_pt_chat_inbox');
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<void> _refresh() async {
    final pending = _load();
    setState(() {
      _threads = pending;
    });
    try {
      await pending;
    } catch (_) {
      // FutureBuilder displays the request error.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    unawaited(_receiptSubscription?.cancel());
    final channel = _channel;
    if (channel != null) unawaited(_client.removeChannel(channel));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: mix4AppBar(
          title: 'Mesajlar',
          eyebrow: 'H2H FITNESS',
          icon: Icons.chat_bubble_outline_rounded,
          actions: [
            IconButton(
              onPressed: _refresh,
              tooltip: 'Yenile',
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _threads,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Mix4EmptyState(
                icon: Icons.cloud_off_outlined,
                title: 'Sohbetler yüklenemedi',
                message: isMissingPtChatFunction(snapshot.error!)
                    ? 'Canlı mesajlaşma kurulumu eksik. Salon yöneticisine bildir.'
                    : 'Bağlantını kontrol edip yenile.',
              );
            }
            if (!snapshot.hasData)
              return const Center(child: CircularProgressIndicator());
            final threads = snapshot.data!;
            if (threads.isEmpty) {
              return const Mix4EmptyState(
                icon: Icons.chat_bubble_outline,
                title: 'Henüz sohbet yok',
                message: 'Aktif PT ve üye atamaları burada görünür.',
              );
            }
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                itemCount: threads.length,
                separatorBuilder: (_, __) => const SizedBox(height: 6),
                itemBuilder: (context, index) {
                  final thread = threads[index];
                  final name = thread['peer_name'] as String? ?? 'Sohbet';
                  final unread = (thread['unread_count'] as num?)?.toInt() ?? 0;
                  final sentAt = _messageDate(thread['last_message_at']);
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppTheme.panelRaised,
                        foregroundColor: AppTheme.lime,
                        child: Text(
                          name.trim().isEmpty
                              ? '•'
                              : name.trim().characters.first.toUpperCase(),
                        ),
                      ),
                      title: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight:
                              unread > 0 ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        thread['last_message'] as String? ?? 'Sohbeti başlat',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: sentAt == null
                          ? null
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  DateUtils.isSameDay(sentAt, DateTime.now())
                                      ? _clock(sentAt)
                                      : MaterialLocalizations.of(
                                          context,
                                        ).formatCompactDate(sentAt),
                                  style: const TextStyle(
                                    color: AppTheme.muted,
                                    fontSize: 10,
                                  ),
                                ),
                                if (unread > 0)
                                  Badge(
                                    label:
                                        Text(unread > 99 ? '99+' : '$unread'),
                                    backgroundColor: AppTheme.lime,
                                    textColor: AppTheme.onAccent,
                                  ),
                              ],
                            ),
                      onTap: () async {
                        await _openThread(Navigator.of(context), thread);
                        if (mounted) await _refresh();
                      },
                    ),
                  );
                },
              ),
            );
          },
        ),
      );
}

DateTime? _messageDate(Object? value) =>
    DateTime.tryParse(value?.toString() ?? '')?.toLocal();

String _clock(DateTime date) =>
    '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

class _PtConversationScreen extends StatefulWidget {
  const _PtConversationScreen({
    required this.ptId,
    required this.memberId,
    required this.peerName,
  });

  final String ptId;
  final String memberId;
  final String peerName;

  @override
  State<_PtConversationScreen> createState() => _PtConversationScreenState();
}

class _PtConversationScreenState extends State<_PtConversationScreen>
    with WidgetsBindingObserver {
  final _client = Supabase.instance.client;
  final _input = TextEditingController();
  final _scrollController = ScrollController();
  late Future<List<Map<String, dynamic>>> _messages;
  RealtimeChannel? _channel;
  bool _sending = false;
  bool _markingRead = false;
  List<Map<String, dynamic>>? _lastReadBatch;
  String? _requestId;
  String? _requestBody;
  String? _sendError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _messages = _loadMessages();
    _subscribe();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _input.dispose();
    _scrollController.dispose();
    final channel = _channel;
    if (channel != null) {
      unawaited(_client.removeChannel(channel));
    }
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _loadMessages() async {
    final available = await _client.rpc<bool>(
      'pt_chat_is_available',
      params: {'target_pt': widget.ptId, 'target_member': widget.memberId},
    );
    if (!available) throw StateError('Conversation unavailable');
    final rows = await _client
        .from('pt_member_messages')
        .select('id,sender_id,message,created_at,read_at')
        .eq('pt_id', widget.ptId)
        .eq('member_id', widget.memberId)
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(200);
    return newestMessagesFirst(List<Map<String, dynamic>>.from(rows));
  }

  void _reloadMessages() {
    if (!mounted) return;
    setState(() {
      _messages = _loadMessages();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _reloadMessages();
  }

  void _subscribe() {
    _channel = _client
        .channel('pt-chat:${widget.ptId}:${widget.memberId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'pt_member_messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'pt_id',
            value: widget.ptId,
          ),
          callback: (payload) {
            final row = payload.newRecord;
            if (row.isNotEmpty && row['member_id'] != widget.memberId) return;
            _reloadMessages();
          },
        )
        .subscribe();
  }

  bool _canMarkRead(String userId) =>
      _client.auth.currentUser?.id == userId &&
      ModalRoute.isCurrentOf(context) == true &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  void _scheduleRead(List<Map<String, dynamic>> rows, String? userId) {
    if (userId == null ||
        _markingRead ||
        identical(_lastReadBatch, rows) ||
        !_canMarkRead(userId) ||
        !rows.any(
            (row) => row['sender_id'] != userId && row['read_at'] == null)) {
      return;
    }
    _lastReadBatch = rows;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_canMarkRead(userId)) {
        _lastReadBatch = null;
        return;
      }
      unawaited(_markRead(userId));
    });
  }

  Future<void> _markRead(String userId) async {
    _markingRead = true;
    try {
      await _client.rpc(
        'mark_pt_member_messages_read',
        params: {'target_pt': widget.ptId, 'target_member': widget.memberId},
      );
      if (_client.auth.currentUser?.id == userId) _readReceipts.add(userId);
    } catch (_) {
      // Leave the server's unread count intact if the receipt failed.
    } finally {
      _markingRead = false;
      // A newer message batch may have rendered while the receipt was pending.
      if (mounted) setState(() {});
    }
  }

  Future<void> _send() async {
    final message = _input.text.trim();
    if (message.isEmpty || _sending) return;
    if (_requestId == null || _requestBody != message) {
      final random = Random.secure();
      _requestId = List.generate(
        16,
        (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      _requestBody = message;
    }
    setState(() {
      _sending = true;
      _sendError = null;
    });
    try {
      await _client.rpc(
        'send_pt_chat_once',
        params: {
          'target_pt': widget.ptId,
          'target_member': widget.memberId,
          'message_body': message,
          'client_request_id': _requestId,
        },
      );
      if (!mounted) return;
      if (_input.text.trim() == message) _input.clear();
      _requestId = null;
      _requestBody = null;
      _reloadMessages();
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _sendError = error is PostgrestException &&
                  error.code == '42501'
              ? 'Bu sohbete erişim sona erdi.'
              : isMissingPtChatFunction(error)
                  ? 'Canlı mesajlaşma kurulumu eksik. Salon yöneticisine bildir.'
                  : 'Gönderilemedi. Tekrar göndermek için düğmeye dokun.',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _reportConversation() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;
    var reason = '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sohbeti bildir'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Bildirimin salon yönetimine iletilir. Sohbetin tamamı otomatik paylaşılmaz. Gereksiz kişisel veya sağlık bilgisi ekleme.'),
            const SizedBox(height: 12),
            TextField(
              maxLength: 500,
              maxLines: 3,
              onChanged: (text) => reason = text,
              decoration: const InputDecoration(labelText: 'Bildirim nedeni'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Bildir')),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    if (reason.trim().isEmpty || reason.trim().length > 500) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bildirim nedenini yaz.')));
      return;
    }
    if (_client.auth.currentUser?.id != userId) return;
    try {
      await _client.from('complaints').insert({
        'member_id': userId,
        'subject': 'PT sohbeti bildirimi',
        'message': reason.trim(),
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bildirim yönetime iletildi.')));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bildirim gönderilemedi. Tekrar dene.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final myId = _client.auth.currentUser?.id;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.peerName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Sohbeti bildir',
            onPressed: _reportConversation,
            icon: const Icon(Icons.flag_outlined),
          ),
          IconButton(
            tooltip: 'Yenile',
            onPressed: _reloadMessages,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _messages,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done &&
                    !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return const Center(
                    child: Text(
                      'Sohbet yüklenemedi. Atamanı veya bağlantını kontrol et.',
                    ),
                  );
                }
                final rows = snapshot.data ?? [];
                if (snapshot.connectionState == ConnectionState.done) {
                  _scheduleRead(rows, myId);
                }
                if (rows.isEmpty) {
                  return const Center(
                    child: Text('Sohbeti başlatmak için bir mesaj yaz.'),
                  );
                }
                return ListView.builder(
                  reverse: true,
                  controller: _scrollController,
                  padding: const EdgeInsets.all(14),
                  itemCount: rows.length,
                  itemBuilder: (context, index) {
                    final row = rows[index];
                    final mine = row['sender_id'] == myId;
                    final date = _messageDate(row['created_at']);
                    final previous = index + 1 < rows.length
                        ? _messageDate(rows[index + 1]['created_at'])
                        : null;
                    final showDate =
                        date != null && !DateUtils.isSameDay(date, previous);
                    return Column(
                      key: ValueKey(row['id']),
                      children: [
                        if (showDate)
                          Padding(
                            padding: const EdgeInsets.only(top: 8, bottom: 12),
                            child: Text(
                              MaterialLocalizations.of(
                                context,
                              ).formatCompactDate(date),
                              style: const TextStyle(
                                color: AppTheme.muted,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        Align(
                          alignment: mine
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.sizeOf(context).width * .82,
                            ),
                            margin: const EdgeInsets.only(bottom: 9),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: mine ? AppTheme.lime : AppTheme.panel,
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(16),
                                topRight: const Radius.circular(16),
                                bottomLeft: Radius.circular(mine ? 16 : 4),
                                bottomRight: Radius.circular(mine ? 4 : 16),
                              ),
                              border: Border.all(color: AppTheme.surfaceBorder),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  row['message']?.toString() ?? '',
                                  style: TextStyle(
                                    color:
                                        mine ? AppTheme.onAccent : AppTheme.ink,
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      date == null ? '' : _clock(date),
                                      style: TextStyle(
                                        color: mine
                                            ? AppTheme.onAccent
                                            : AppTheme.muted,
                                        fontSize: 11,
                                      ),
                                    ),
                                    if (mine) ...[
                                      const SizedBox(width: 5),
                                      Icon(
                                        row['read_at'] == null
                                            ? Icons.done
                                            : Icons.done_all,
                                        size: 13,
                                        color: AppTheme.onAccent,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        row['read_at'] == null
                                            ? 'Gönderildi'
                                            : 'Görüldü',
                                        style: const TextStyle(
                                          color: AppTheme.onAccent,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
          if (_sendError != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(
                _sendError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 2000,
                      decoration: const InputDecoration(
                        hintText: 'Mesajını yaz…',
                        counterText: '',
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Gönder',
                    onPressed: _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
