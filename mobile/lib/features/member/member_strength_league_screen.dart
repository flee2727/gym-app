import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/mix4_ui.dart';
import 'strength_leaderboard_panel.dart';

typedef StrengthLeagueLoader
    = Future<({List<Map<String, dynamic>> events, Set<String> joined})>
        Function();

/// Voluntary community events, independent from exercise records or rankings.
class MemberStrengthLeagueScreen extends StatefulWidget {
  const MemberStrengthLeagueScreen(
      {super.key, this.loadEvents, this.leaderboardPanel});
  final StrengthLeagueLoader? loadEvents;
  final Widget? leaderboardPanel;
  @override
  State<MemberStrengthLeagueScreen> createState() =>
      _MemberStrengthLeagueScreenState();
}

class _MemberStrengthLeagueScreenState
    extends State<MemberStrengthLeagueScreen> {
  SupabaseClient get _db => Supabase.instance.client;
  late Future<({List<Map<String, dynamic>> events, Set<String> joined})> _data;
  bool _joinedOnly = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  Future<({List<Map<String, dynamic>> events, Set<String> joined})>
      _load() async {
    final loader = widget.loadEvents;
    if (loader != null) return loader();
    final uid = _db.auth.currentUser?.id;
    if (uid == null) throw StateError('Oturum gerekli');
    final results = await Future.wait([
      _db
          .from('community_events')
          .select('id,title,description,starts_at,ends_at,location')
          .gte('ends_at', DateTime.now().toUtc().toIso8601String())
          .order('starts_at')
          .limit(100),
      _db
          .from('community_event_attendees')
          .select('event_id')
          .eq('user_id', uid),
    ]).timeout(const Duration(seconds: 15));
    return (
      events: List<Map<String, dynamic>>.from(results[0]),
      joined: results[1].map((r) => r['event_id'].toString()).toSet()
    );
  }

  void _refresh() => setState(() => _data = _load());

  Future<void> _rsvp(String id, bool joined) async {
    if (_busy || _db.auth.currentUser == null) return;
    setState(() => _busy = true);
    try {
      final uid = _db.auth.currentUser!.id;
      if (joined) {
        await _db
            .from('community_event_attendees')
            .delete()
            .eq('event_id', id)
            .eq('user_id', uid);
      } else {
        await _db
            .from('community_event_attendees')
            .insert({'event_id': id, 'user_id': uid});
      }
      if (mounted) _refresh();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content:
                Text('Katılım güncellenemedi. Etkinlik durumunu kontrol et.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _date(Object? raw) {
    final d = DateTime.tryParse(raw?.toString() ?? '')
        ?.toUtc()
        .add(const Duration(hours: 3));
    if (d == null) return 'Tarih belirtilmedi';
    return '${d.day}.${d.month}.${d.year} • ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('H2H Güç Ligi'), actions: [
          IconButton(
              tooltip: 'Yenile',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh)),
        ]),
        body: FutureBuilder(
            future: _data,
            builder: (context, snapshot) {
              final data = snapshot.data;
              final events = data?.events ?? <Map<String, dynamic>>[];
              final joined = data?.joined ?? <String>{};
              final visible = events
                  .where((e) => !_joinedOnly || joined.contains(e['id']))
                  .toList();
              return ListView(padding: const EdgeInsets.all(18), children: [
                Card(
                    child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Mix4PageHeader(
                          eyebrow: 'TOPLULUK',
                          title: 'H2H topluluğu',
                          subtitle:
                              'Salon etkinliklerini keşfet, istersen katıl.',
                        ))),
                const SizedBox(height: 18),
                widget.leaderboardPanel ?? const StrengthLeaderboardPanel(),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  ChoiceChip(
                      label: const Text('Yaklaşan etkinlikler'),
                      selected: !_joinedOnly,
                      onSelected: (_) => setState(() => _joinedOnly = false)),
                  ChoiceChip(
                      label: const Text('Katılacaklarım'),
                      selected: _joinedOnly,
                      onSelected: (_) => setState(() => _joinedOnly = true)),
                ]),
                const SizedBox(height: 16),
                if (snapshot.connectionState != ConnectionState.done)
                  const Center(
                      child: Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator()))
                else if (snapshot.hasError)
                  Card(
                      child: ListTile(
                          title: const Text('Etkinlikler yüklenemedi.'),
                          trailing: IconButton(
                              onPressed: _refresh,
                              icon: const Icon(Icons.refresh))))
                else if (visible.isEmpty)
                  Card(
                      child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(_joinedOnly
                              ? 'Henüz katılmayı seçtiğin yaklaşan etkinlik yok.'
                              : 'Henüz yaklaşan salon etkinliği yok.')))
                else
                  for (final event in visible) ...[
                    Card(
                        child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(children: [
                                    const CircleAvatar(
                                        backgroundColor: AppTheme.accentSoft,
                                        child: Icon(
                                            Icons.event_available_outlined,
                                            color: AppTheme.orange)),
                                    const SizedBox(width: 12),
                                    Expanded(
                                        child: Text(
                                            event['title']?.toString() ??
                                                'Salon etkinliği',
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleLarge)),
                                  ]),
                                  const SizedBox(height: 12),
                                  Text(_date(event['starts_at']),
                                      style: const TextStyle(
                                          color: AppTheme.orange)),
                                  if ((event['location']?.toString() ?? '')
                                      .isNotEmpty)
                                    Text(event['location'].toString()),
                                  if ((event['description']?.toString() ?? '')
                                      .isNotEmpty)
                                    Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: Text(
                                            event['description'].toString())),
                                  const SizedBox(height: 14),
                                  if (joined.contains(event['id']))
                                    OutlinedButton.icon(
                                        onPressed: _busy
                                            ? null
                                            : () => _rsvp(
                                                event['id'].toString(), true),
                                        icon: const Icon(
                                            Icons.check_circle_outline),
                                        label: const Text('Katılımı iptal et'))
                                  else if (DateTime.tryParse(
                                              event['starts_at'].toString())
                                          ?.isAfter(DateTime.now()) ==
                                      true)
                                    FilledButton.icon(
                                        onPressed: _busy
                                            ? null
                                            : () => _rsvp(
                                                event['id'].toString(), false),
                                        icon: const Icon(Icons.event_available),
                                        label: const Text('Katıl'))
                                  else
                                    const Text('Etkinlik başladı'),
                                ]))),
                    const SizedBox(height: 12),
                  ],
              ]);
            }),
      );
}
