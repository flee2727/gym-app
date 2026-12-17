import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';

class MemberStrengthLeagueScreen extends StatefulWidget {
  const MemberStrengthLeagueScreen({super.key});

  @override
  State<MemberStrengthLeagueScreen> createState() => _MemberStrengthLeagueScreenState();
}

class _MemberStrengthLeagueScreenState extends State<MemberStrengthLeagueScreen> {
  final _client = Supabase.instance.client;
  final _displayName = TextEditingController();
  late Future<List<Map<String, dynamic>>> _exercises;
  bool _showStrength = false;
  bool _loadingSettings = true;
  bool _saving = false;
  String? _exerciseId;
  int _windowDays = 30;

  @override
  void initState() {
    super.initState();
    _exercises = _loadExercises();
    _loadSettings();
  }

  @override
  void dispose() {
    _displayName.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _loadExercises() async {
    final rows = await _client.from('exercises').select('id,name,muscle_group').order('name');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> _loadSettings() async {
    try {
      final row = await _client.from('member_leaderboard_settings')
          .select('display_name,show_strength')
          .eq('member_id', _client.auth.currentUser!.id)
          .maybeSingle();
      if (!mounted) return;
      if (row != null) {
        _displayName.text = row['display_name'] as String? ?? '';
        _showStrength = row['show_strength'] as bool? ?? false;
      }
    } catch (_) {
      // A missing preference is the safe default: hidden from rankings.
    } finally {
      if (mounted) setState(() => _loadingSettings = false);
    }
  }

  Future<void> _saveSettings() async {
    final alias = _displayName.text.trim();
    if (alias.length < 2 || alias.length > 24) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Takma ad 2–24 karakter olmalı.')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await _client.from('member_leaderboard_settings').upsert({
        'member_id': _client.auth.currentUser!.id,
        'display_name': alias,
        'show_strength': _showStrength,
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Görünürlük tercihin kaydedildi.')),
      );
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tercih kaydedilemedi. Daha sonra tekrar dene.')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<List<Map<String, dynamic>>> _loadRanking() async {
    final id = _exerciseId;
    if (id == null) return [];
    final rows = await _client.rpc('get_member_strength_leaderboard', params: {
      'target_exercise': id,
      'window_days': _windowDays,
    });
    return List<Map<String, dynamic>>.from(rows as List);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('H2H GÜÇ LİGİ')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _exercises,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) return const Center(child: Text('Egzersiz listesi yüklenemedi.'));
        final exercises = snapshot.data ?? [];
        if (exercises.isEmpty) return const Center(child: Text('Henüz egzersiz tanımı bulunmuyor.'));
        _exerciseId ??= exercises.first['id'] as String;
        return ListView(padding: const EdgeInsets.all(18), children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF263B50), Color(0xFF142236)]),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppTheme.lime.withValues(alpha: .3)),
            ),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('KENDİ GELİŞİMİNİ PAYLAŞ', style: TextStyle(color: AppTheme.lime, fontWeight: FontWeight.w900, letterSpacing: 1)),
              SizedBox(height: 8),
              Text('Güç Ligi', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900)),
              SizedBox(height: 6),
              Text('Antrenman kayıtlarından oluşan, takma adla katılabileceğin isteğe bağlı sıralama.', style: TextStyle(color: AppTheme.muted)),
            ]),
          ),
          const SizedBox(height: 16),
          Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('GİZLİLİK VE KATILIM', style: TextStyle(color: AppTheme.lime, fontWeight: FontWeight.w800, letterSpacing: 1)),
              const SizedBox(height: 10),
              if (_loadingSettings) const LinearProgressIndicator(),
              TextField(
                controller: _displayName,
                maxLength: 24,
                decoration: const InputDecoration(labelText: 'Liderlik tablosunda görünecek takma ad'),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _showStrength,
                onChanged: _loadingSettings ? null : (value) => setState(() => _showStrength = value),
                title: const Text('Güç sıralamasında görün'),
                subtitle: const Text('Kapalıysa kayıtların sıralamada gösterilmez.'),
              ),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving || _loadingSettings ? null : _saveSettings,
                  child: Text(_saving ? 'Kaydediliyor…' : 'Tercihimi kaydet'),
                ),
              ),
            ]),
          )),
          const SizedBox(height: 12),
          const Text('SIRALAMA', style: TextStyle(color: AppTheme.lime, fontWeight: FontWeight.w900, letterSpacing: 1)),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _exerciseId,
            decoration: const InputDecoration(labelText: 'Egzersiz'),
            items: exercises.map((exercise) => DropdownMenuItem(
              value: exercise['id'] as String,
              child: Text(exercise['name'] as String),
            )).toList(),
            onChanged: (value) => setState(() => _exerciseId = value),
          ),
          const SizedBox(height: 10),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 7, label: Text('7 gün')),
              ButtonSegment(value: 30, label: Text('30 gün')),
              ButtonSegment(value: 90, label: Text('90 gün')),
            ],
            selected: {_windowDays},
            onSelectionChanged: (values) => setState(() => _windowDays = values.first),
          ),
          const SizedBox(height: 10),
          FutureBuilder<List<Map<String, dynamic>>>(
            key: ValueKey('$_exerciseId-$_windowDays'),
            future: _loadRanking(),
            builder: (context, ranking) {
              if (ranking.connectionState != ConnectionState.done) {
                return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
              }
              if (ranking.hasError) return const Card(child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Sıralama şu anda yüklenemiyor. Katılım tercihini kaydedip tekrar dene.'),
              ));
              final rows = ranking.data ?? [];
              if (rows.isEmpty) return const Card(child: Padding(
                padding: EdgeInsets.all(18),
                child: Text('Bu dönemde paylaşılmış kayıt yok. Antrenmanlarını kaydet ve istersen sıralamaya katıl.'),
              ));
              return Card(child: Column(children: [
                for (var i = 0; i < rows.length; i++)
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: i < 3 ? AppTheme.lime.withValues(alpha: .16) : null,
                      child: Text('${rows[i]['leaderboard_rank'] ?? i + 1}', style: const TextStyle(fontWeight: FontWeight.w900)),
                    ),
                    title: Text(rows[i]['display_name'] as String? ?? 'Sporcu'),
                    subtitle: Text('${rows[i]['reps']} tekrar • ${DateTime.tryParse(rows[i]['recorded_at']?.toString() ?? '')?.toLocal().toString().split('.').first ?? ''}'),
                    trailing: Text('${rows[i]['best_weight']} kg', style: const TextStyle(fontWeight: FontWeight.w900, color: AppTheme.lime)),
                  ),
              ]));
            },
          ),
          const SizedBox(height: 12),
          const Text(
            'Kayıtlar üyelerin antrenman günlüklerinden alınır ve bağımsız olarak doğrulanmaz. Bu sıralama yarışma veya maksimum ağırlık denemesi çağrısı değildir; yalnızca normal antrenman kayıtlarını gösterir. Güvenli form ve kişisel gelişim her zaman sıralamadan önemlidir.',
            style: TextStyle(color: AppTheme.muted, fontSize: 12),
          ),
        ]);
      },
    ),
  );
}
