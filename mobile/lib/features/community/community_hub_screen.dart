import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CommunityHubScreen extends StatefulWidget {
  const CommunityHubScreen({super.key});

  @override
  State<CommunityHubScreen> createState() => _CommunityHubScreenState();
}

class _CommunityHubScreenState extends State<CommunityHubScreen>
    with SingleTickerProviderStateMixin {
  final _client = Supabase.instance.client;
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  late final TabController _tabs;
  late Future<List<Map<String, dynamic>>> _messages;
  late Future<List<Map<String, dynamic>>> _events;
  late Future<String> _role;
  RealtimeChannel? _channel;
  bool _sending = false;
  bool _creatingEvent = false;
  String? _rsvpBusy;

  String? get _userId => _client.auth.currentUser?.id;
  bool get _isMember => _roleValue == 'member';
  String _roleValue = '';

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _messages = _loadMessages();
    _events = _loadEvents();
    _role = _loadRole();
    _role.then((value) {
      if (mounted) setState(() => _roleValue = value);
    });
    _subscribe();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _messageController.dispose();
    _scrollController.dispose();
    final channel = _channel;
    if (channel != null) unawaited(_client.removeChannel(channel));
    super.dispose();
  }

  Future<String> _loadRole() async {
    final uid = _userId;
    if (uid == null) return '';
    final row = await _client.from('profiles').select('role').eq('id', uid).single();
    return row['role']?.toString() ?? '';
  }

  Future<List<Map<String, dynamic>>> _loadMessages() async {
    final rows = await _client.from('community_messages')
        .select('id,sender_id,sender_name,sender_role,body,created_at')
        .order('created_at', ascending: false)
        .limit(100);
    return List<Map<String, dynamic>>.from(rows.reversed);
  }

  Future<List<Map<String, dynamic>>> _loadEvents() async {
    final rows = await _client.from('community_events')
        .select('id,title,description,starts_at,ends_at,location,capacity,created_by')
        .gte('ends_at', DateTime.now().toUtc().toIso8601String())
        .order('starts_at');
    return List<Map<String, dynamic>>.from(rows);
  }

  void _subscribe() {
    _channel = _client.channel('gym-community-feed')
      .onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'community_messages',
        callback: (_) => _refreshMessages(),
      )
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'community_events',
        callback: (_) => _refreshEvents(),
      )
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'community_event_attendees',
        callback: (_) => _refreshEvents(),
      )
      .subscribe();
  }

  void _refreshMessages() {
    if (!mounted) return;
    setState(() => _messages = _loadMessages());
  }

  void _refreshEvents() {
    if (!mounted) return;
    setState(() => _events = _loadEvents());
  }

  String _dateTime(Object? raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    if (date == null) return 'Tarih belirtilmedi';
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year} • ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _sendMessage() async {
    final body = _messageController.text.trim();
    final uid = _userId;
    if (body.isEmpty || uid == null || _sending) return;
    setState(() => _sending = true);
    try {
      await _client.from('community_messages').insert({
        'sender_id': uid,
        'body': body,
      });
      _messageController.clear();
      _refreshMessages();
    } catch (error) {
      if (mounted) _showMessage('Mesaj gönderilemedi. Aktif üyelik ve erişim yetkini kontrol et.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _showMessage(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _createEvent() async {
    final uid = _userId;
    if (uid == null || _creatingEvent) return;
    final title = TextEditingController();
    final description = TextEditingController();
    final location = TextEditingController();
    final capacity = TextEditingController();
    DateTime startsAt = DateTime.now().add(const Duration(days: 1));
    startsAt = DateTime(startsAt.year, startsAt.month, startsAt.day, 18);
    DateTime endsAt = startsAt.add(const Duration(hours: 1));
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, refresh) => AlertDialog(
          title: const Text('Yeni salon etkinliği'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: title, maxLength: 100, decoration: const InputDecoration(labelText: 'Etkinlik adı')),
              TextField(controller: description, maxLines: 3, maxLength: 2000, decoration: const InputDecoration(labelText: 'Açıklama')),
              TextField(controller: location, maxLength: 160, decoration: const InputDecoration(labelText: 'Yer (isteğe bağlı)')),
              TextField(controller: capacity, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Kişi sınırı (boş bırakılabilir)')),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Başlangıç'),
                subtitle: Text(_dateTime(startsAt.toIso8601String())),
                onTap: () async {
                  final date = await showDatePicker(context: dialogContext, initialDate: startsAt, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)));
                  if (date == null || !dialogContext.mounted) return;
                  final time = await showTimePicker(context: dialogContext, initialTime: TimeOfDay.fromDateTime(startsAt));
                  if (time != null) refresh(() {
                    startsAt = DateTime(date.year, date.month, date.day, time.hour, time.minute);
                    if (!endsAt.isAfter(startsAt)) endsAt = startsAt.add(const Duration(hours: 1));
                  });
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Bitiş'),
                subtitle: Text(_dateTime(endsAt.toIso8601String())),
                onTap: () async {
                  final date = await showDatePicker(context: dialogContext, initialDate: endsAt, firstDate: startsAt, lastDate: DateTime.now().add(const Duration(days: 366)));
                  if (date == null || !dialogContext.mounted) return;
                  final time = await showTimePicker(context: dialogContext, initialTime: TimeOfDay.fromDateTime(endsAt));
                  if (time != null) refresh(() => endsAt = DateTime(date.year, date.month, date.day, time.hour, time.minute));
                },
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Oluştur')),
          ],
        ),
      ),
    );
    if (saved != true) {
      title.dispose(); description.dispose(); location.dispose(); capacity.dispose();
      return;
    }
    final parsedCapacity = int.tryParse(capacity.text.trim());
    if (title.text.trim().length < 3 || !endsAt.isAfter(startsAt) ||
        startsAt.isBefore(DateTime.now()) ||
        (capacity.text.trim().isNotEmpty && (parsedCapacity == null || parsedCapacity < 2 || parsedCapacity > 500))) {
      _showMessage('Etkinlik bilgilerini ve tarih aralığını kontrol et.');
    } else {
      setState(() => _creatingEvent = true);
      try {
        await _client.from('community_events').insert({
          'title': title.text.trim(),
          'description': description.text.trim(),
          'location': location.text.trim(),
          'capacity': parsedCapacity,
          'starts_at': startsAt.toUtc().toIso8601String(),
          'ends_at': endsAt.toUtc().toIso8601String(),
          'created_by': uid,
        });
        _refreshEvents();
        if (mounted) _showMessage('Etkinlik oluşturuldu. Salon topluluğuna bildirildi.');
      } catch (_) {
        if (mounted) _showMessage('Etkinlik oluşturulamadı. Yalnızca yetkili salon personeli etkinlik oluşturabilir.');
      } finally {
        if (mounted) setState(() => _creatingEvent = false);
      }
    }
    title.dispose(); description.dispose(); location.dispose(); capacity.dispose();
  }

  Future<void> _toggleRsvp(String eventId, bool joined) async {
    final uid = _userId;
    if (uid == null || _rsvpBusy != null) return;
    setState(() => _rsvpBusy = eventId);
    try {
      if (joined) {
        await _client.from('community_event_attendees')
            .delete().eq('event_id', eventId).eq('user_id', uid);
        if (mounted) _showMessage('Etkinlik katılımın iptal edildi.');
      } else {
        await _client.from('community_event_attendees').insert({
          'event_id': eventId,
          'user_id': uid,
        });
        if (mounted) _showMessage('Etkinliğe katılımın kaydedildi.');
      }
      _refreshEvents();
    } catch (_) {
      if (mounted) _showMessage('Katılım kaydedilemedi. Etkinlik kapasitesi dolmuş veya etkinlik başlamış olabilir.');
    } finally {
      if (mounted) setState(() => _rsvpBusy = null);
    }
  }

  Future<void> _requestPtMeeting() async {
    final uid = _userId;
    if (uid == null) return;
    try {
      final today = DateTime.now().toIso8601String().substring(0, 10);
      final assignments = await _client.from('pt_assignments')
          .select('staff_id,staff:profiles!pt_assignments_staff_id_fkey(id,full_name)')
          .eq('member_id', uid)
          .eq('staff_role', 'pt')
          .eq('active', true)
          .lte('starts_on', today)
          .or('ends_on.is.null,ends_on.gte.$today');
      final pts = List<Map<String, dynamic>>.from(assignments);
      if (!mounted) return;
      if (pts.isEmpty) {
        _showMessage('Henüz sana atanmış aktif bir PT bulunmuyor.');
        return;
      }
      String ptId = pts.first['staff_id'] as String;
      final note = TextEditingController();
      DateTime startsAt = DateTime.now().add(const Duration(days: 1));
      startsAt = DateTime(startsAt.year, startsAt.month, startsAt.day, 18);
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, refresh) => AlertDialog(
            title: const Text('PT ile özel görüşme talebi'),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                value: ptId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'PT eğitmenin'),
                items: pts.map((row) {
                  final staff = row['staff'] as Map? ?? {};
                  return DropdownMenuItem(value: row['staff_id'] as String, child: Text(staff['full_name']?.toString() ?? 'PT'));
                }).toList(),
                onChanged: (value) { if (value != null) refresh(() => ptId = value); },
              ),
              TextField(controller: note, maxLength: 500, maxLines: 3, decoration: const InputDecoration(labelText: 'Görüşme konusu (isteğe bağlı)')),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Tercih ettiğin tarih ve saat'),
                subtitle: Text(_dateTime(startsAt.toIso8601String())),
                onTap: () async {
                  final date = await showDatePicker(context: dialogContext, initialDate: startsAt, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 90)));
                  if (date == null || !dialogContext.mounted) return;
                  final time = await showTimePicker(context: dialogContext, initialTime: TimeOfDay.fromDateTime(startsAt));
                  if (time != null) refresh(() => startsAt = DateTime(date.year, date.month, date.day, time.hour, time.minute));
                },
              ),
            ]),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Vazgeç')),
              FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Talep gönder')),
            ],
          ),
        ),
      );
      if (saved == true) {
        if (startsAt.isBefore(DateTime.now())) {
          _showMessage('Görüşme tarihi gelecekte olmalı.');
        } else {
          await _client.rpc('member_request_pt_appointment', params: {
            'target_pt': ptId,
            'appointment_start': startsAt.toUtc().toIso8601String(),
            'member_message': note.text.trim(),
          });
          if (mounted) _showMessage('PT görüşme talebin gönderildi. Yanıt geldiğinde bildirim alacaksın.');
        }
      }
      note.dispose();
    } catch (_) {
      if (mounted) _showMessage('PT görüşme talebi gönderilemedi. Aktif üyelik ve PT atamanı kontrol et.');
    }
  }

  Widget _chatTab() => Column(children: [
    Expanded(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _messages,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return const Center(child: Text('Topluluk mesajları yüklenemedi. Aktif üyelik erişimini kontrol et.'));
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) return const Center(child: Text('Salon topluluğunda ilk mesajı sen paylaş.'));
          return ListView.builder(
            reverse: false,
            padding: const EdgeInsets.all(14),
            itemCount: rows.length,
            itemBuilder: (context, index) {
              final row = rows[index];
              final mine = row['sender_id'] == _userId;
              final role = row['sender_role']?.toString() ?? 'member';
              final roleLabel = {'owner':'Yönetici','pt':'PT','dietitian':'Diyetisyen','reception':'Resepsiyon','member':'Üye'}[role] ?? 'Üye';
              return Align(
                alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .84),
                  margin: const EdgeInsets.only(bottom: 9),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: mine ? Theme.of(context).colorScheme.primaryContainer : Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${row['sender_name'] ?? 'Kullanıcı'} • $roleLabel', style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 5),
                    Text(row['body']?.toString() ?? ''),
                    const SizedBox(height: 4),
                    Align(alignment: Alignment.centerRight, child: Text(_dateTime(row['created_at']), style: Theme.of(context).textTheme.labelSmall)),
                  ]),
                ),
              );
            },
          );
        },
      ),
    ),
    SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Row(children: [
          Expanded(child: TextField(controller: _messageController, minLines: 1, maxLines: 4, maxLength: 2000, decoration: const InputDecoration(hintText: 'Salon topluluğuna yaz…', counterText: ''))),
          const SizedBox(width: 8),
          IconButton.filled(onPressed: _sending ? null : _sendMessage, icon: _sending ? const SizedBox(width: 18,height: 18,child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send)),
        ]),
      ),
    ),
  ]);

  Widget _eventsTab() => FutureBuilder<List<Map<String, dynamic>>>(
    future: _events,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
      if (snapshot.hasError) return const Center(child: Text('Etkinlikler yüklenemedi.'));
      final events = snapshot.data ?? [];
      return RefreshIndicator(
        onRefresh: () async => _refreshEvents(),
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            if (_roleValue != 'member')
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FilledButton.icon(onPressed: _creatingEvent ? null : _createEvent, icon: const Icon(Icons.add), label: const Text('Etkinlik oluştur')),
              ),
            if (events.isEmpty)
              const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: Text('Yaklaşan etkinlik bulunmuyor.'))),
            ...events.map((event) => _EventCard(
              event: event,
              currentUserId: _userId,
              busy: _rsvpBusy == event['id'],
              onRsvp: _toggleRsvp,
              dateLabel: _dateTime,
            )),
          ],
        ),
      );
    },
  );

  Widget _requestsTab() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.support_agent, size: 48),
        const SizedBox(height: 12),
        const Text('PT eğitmeninle özel bir görüşme planla.', textAlign: TextAlign.center),
        const SizedBox(height: 14),
        FilledButton.icon(onPressed: _requestPtMeeting, icon: const Icon(Icons.event_available), label: const Text('PT görüşmesi talep et')),
      ]),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('SALON TOPLULUĞU', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .5)),
      bottom: TabBar(
        controller: _tabs,
        tabs: [
          const Tab(icon: Icon(Icons.forum_outlined), text: 'Sohbet'),
          const Tab(icon: Icon(Icons.event_outlined), text: 'Etkinlikler'),
          if (_roleValue == 'member') const Tab(icon: Icon(Icons.support_agent), text: 'PT görüşmesi'),
          if (_roleValue != 'member') const Tab(icon: Icon(Icons.groups_outlined), text: 'Salon'),
        ],
      ),
    ),
    body: FutureBuilder<String>(
      future: _role,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError || snapshot.data == null || snapshot.data!.isEmpty) return const Center(child: Text('Kullanıcı rolü doğrulanamadı.'));
        final member = snapshot.data == 'member';
        return TabBarView(
          controller: _tabs,
          children: [
            _chatTab(),
            _eventsTab(),
            if (member) _requestsTab() else const Center(child: Text('Salon topluluğu: üyeler, PT ekibi ve yönetim.')),
          ],
        );
      },
    ),
  );
}

class _EventCard extends StatelessWidget {
  const _EventCard({
    required this.event,
    required this.currentUserId,
    required this.busy,
    required this.onRsvp,
    required this.dateLabel,
  });

  final Map<String, dynamic> event;
  final String? currentUserId;
  final bool busy;
  final Future<void> Function(String, bool) onRsvp;
  final String Function(Object?) dateLabel;

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
    future: Supabase.instance.client.from('community_event_attendees')
      .select('user_id,display_name').eq('event_id', event['id'] as String)
      .then((rows) => List<Map<String, dynamic>>.from(rows)),
    builder: (context, snapshot) {
      final attendees = snapshot.data ?? [];
      final joined = attendees.any((row) => row['user_id'] == currentUserId);
      final capacity = event['capacity'] as int?;
      final full = capacity != null && attendees.length >= capacity && !joined;
      return Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.event_available),
              const SizedBox(width: 8),
              Expanded(child: Text(event['title']?.toString() ?? 'Salon etkinliği', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
              if (capacity != null) Chip(label: Text('${attendees.length}/$capacity')),
            ]),
            const SizedBox(height: 8),
            Text(dateLabel(event['starts_at'])),
            if ((event['location'] as String? ?? '').isNotEmpty) Text('Yer: ${event['location']}'),
            if ((event['description'] as String? ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(event['description'] as String)),
            if (attendees.isNotEmpty) Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Wrap(spacing: 6, runSpacing: 6, children: attendees.map((row) => Chip(
                visualDensity: VisualDensity.compact,
                avatar: const Icon(Icons.person_outline, size: 15),
                label: Text(row['display_name']?.toString() ?? 'Üye'),
              )).toList()),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Text(snapshot.connectionState == ConnectionState.waiting ? 'Katılımcılar yükleniyor…' : '${attendees.length} katılımcı'),
              const Spacer(),
              if (joined)
                OutlinedButton(onPressed: busy ? null : () => onRsvp(event['id'] as String, true), child: const Text('Katılımı iptal et'))
              else
                FilledButton(onPressed: busy || full ? null : () => onRsvp(event['id'] as String, false), child: Text(full ? 'Kontenjan dolu' : 'Katıl')),
            ]),
          ]),
        ),
      );
    },
  );
}
