import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'member_exercise_log_screen.dart';

/// Participation is optional. Only opted-in, age-verified adults are shown.
class StrengthLeaderboardPanel extends StatefulWidget {
  const StrengthLeaderboardPanel({super.key});
  @override
  State<StrengthLeaderboardPanel> createState() => _StrengthLeaderboardPanelState();
}

class _StrengthLeaderboardPanelState extends State<StrengthLeaderboardPanel> {
  final _db = Supabase.instance.client;
  final _alias = TextEditingController();
  late Future<void> _setup;
  Future<List<Map<String, dynamic>>>? _leaderboard;
  List<Map<String, dynamic>> _exercises = [];
  String? _exerciseId;
  bool _adult = false, _joined = false, _busy = false;

  @override
  void initState() { super.initState(); _setup = _load(); }
  @override
  void dispose() { _alias.dispose(); super.dispose(); }

  Future<void> _load() async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) throw StateError('Oturum gerekli');
    final age = await _db.rpc('my_age_review_status');
    final settings = await _db.from('member_leaderboard_settings').select('display_name,show_strength').eq('member_id', uid).maybeSingle();
    final exercises = await _db.from('exercises').select('id,name').order('name');
    _adult = age == 'adult_review_recorded';
    _joined = settings?['show_strength'] == true;
    _alias.text = settings?['display_name'] as String? ?? '';
    _exercises = List<Map<String, dynamic>>.from(exercises);
    if (!_exercises.any((e) => e['id'] == _exerciseId)) _exerciseId = null;
    if (_adult && _joined && _exerciseId != null) _leaderboard = _fetch();
  }

  Future<List<Map<String, dynamic>>> _fetch() async {
    final rows = await _db.rpc('get_member_strength_leaderboard', params: {'target_exercise': _exerciseId, 'window_days': 30});
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<void> _setParticipation(bool join) async {
    if (_busy) return;
    final name = _alias.text.trim();
    if (join && (name.length < 2 || name.length > 24)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Görünür adın 2–24 karakter olmalı.')));
      return;
    }
    setState(() => _busy = true);
    try {
      await _db.from('member_leaderboard_settings').upsert({
        'member_id': _db.auth.currentUser!.id,
        'display_name': name.isEmpty ? 'Katılımcı' : name,
        'show_strength': join,
      });
      if (!mounted) return;
      setState(() { _joined = join; _leaderboard = join && _exerciseId != null ? _fetch() : null; });
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Katılım tercihi kaydedilemedi.')));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(future: _setup, builder: (context, setup) {
    if (setup.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
    if (setup.hasError) return ListTile(title: const Text('Kuvvet listesi yüklenemedi.'), trailing: IconButton(icon: const Icon(Icons.refresh), onPressed: () => setState(() => _setup = _load())));
    if (!_adult) return const Card(child: ListTile(title: Text('Kuvvet listesi'), subtitle: Text('Paylaşımlı liste, yaşı doğrulanmış yetişkin üyeler içindir. Kendi antrenman kayıtlarını egzersiz kaydı ekranında tutabilirsin.')));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('Kuvvet listesi', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      const Text('Katılım isteğe bağlıdır. Katılırsan seçtiğin ad ve son 30 gündeki hareket, ağırlık ve tekrar bilgilerinin özeti diğer katılımcılara görünür. İstediğin zaman ayrılabilirsin.'),
      const SizedBox(height: 12),
      if (!_joined) ...[
        TextField(controller: _alias, maxLength: 24, decoration: const InputDecoration(labelText: 'Listede görünecek ad')),
        FilledButton(onPressed: _busy ? null : () => _setParticipation(true), child: const Text('Katıl ve kayıtlarımı paylaş')),
      ] else ...[
        Text('Katılıyorsun: ${_alias.text}'),
        TextButton(onPressed: _busy ? null : () => _setParticipation(false), child: const Text('Listeden ayrıl')),
        DropdownButtonFormField<String>(
          value: _exerciseId, isExpanded: true, decoration: const InputDecoration(labelText: 'Hareket seç'),
          items: _exercises.map((e) => DropdownMenuItem(value: e['id'] as String, child: Text(e['name'].toString(), overflow: TextOverflow.ellipsis))).toList(),
          onChanged: (value) => setState(() { _exerciseId = value; _leaderboard = value == null ? null : _fetch(); }),
        ),
        if (_leaderboard != null) FutureBuilder<List<Map<String, dynamic>>>(future: _leaderboard, builder: (context, s) {
          if (s.connectionState != ConnectionState.done) return const LinearProgressIndicator();
          if (s.hasError) return const ListTile(title: Text('Liste yüklenemedi. Daha sonra tekrar dene.'));
          if (s.data?.isEmpty ?? true) return const ListTile(title: Text('Bu hareket için paylaşılan kayıt yok.'));
          return Column(children: [for (final row in s.data!) ListTile(
            leading: CircleAvatar(child: Text('${row['leaderboard_rank']}')),
            title: Text(row['display_name']?.toString() ?? 'Katılımcı'),
            subtitle: Text('${row['reps']} tekrar'), trailing: Text('${row['best_weight']} kg'),
          )]);
        }),
      ],
      OutlinedButton.icon(icon: const Icon(Icons.add), label: const Text('Ağırlık kaydı ekle'), onPressed: () async {
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MemberExerciseLogScreen()));
        if (mounted && _joined && _exerciseId != null) setState(() => _leaderboard = _fetch());
      }),
      const SizedBox(height: 18),
    ]);
  });
}
