import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import 'member_calendar_screen.dart';
import 'member_nutrition_screen.dart';
import 'member_strength_league_screen.dart';

final _client = Supabase.instance.client;
String get _memberId => _client.auth.currentUser!.id;

class MemberGrowthHubScreen extends StatelessWidget {
  const MemberGrowthHubScreen({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('GELİŞİM MERKEZİ', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .6))),
    body: ListView(padding: const EdgeInsets.all(18), children: [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF263B50), Color(0xFF142236)]),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppTheme.lime.withValues(alpha: .35)),
        ),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('HER ANTRENMAN BİR İLERLEME', style: TextStyle(color: AppTheme.lime, fontWeight: FontWeight.w900, letterSpacing: 1.1, fontSize: 11)),
          SizedBox(height: 8),
          Text('Gelişimini takip et.', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          SizedBox(height: 5),
          Text('Antrenman kayıtların, ölçümlerin ve başarıların tek yerde.', style: TextStyle(color: AppTheme.muted)),
        ]),
      ),
      const SizedBox(height: 18),
      _FeatureTile(icon: Icons.insights, title: 'Gelişim raporlarım', subtitle: 'Ölçümler ve antrenman geçmişi', onTap: () => _open(context, const DevelopmentCenterScreen())),
      _FeatureTile(icon: Icons.emoji_events_outlined, title: 'Başarılar ve rozetler', subtitle: 'Tamamladığın hedefler', onTap: () => _open(context, const MemberAchievementsScreen())),
      _FeatureTile(icon: Icons.leaderboard_outlined, title: 'H2H Güç Ligi', subtitle: 'İsteğe bağlı, takma adla güç sıralaması', onTap: () => _open(context, const MemberStrengthLeagueScreen())),
      _FeatureTile(icon: Icons.today_outlined, title: 'Günlük aktivite', subtitle: 'Bugünkü antrenman, öğün ve su kayıtları', onTap: () => _open(context, const DailyActivityScreen())),
      _FeatureTile(icon: Icons.auto_awesome, title: 'AI spor asistanı', subtitle: 'Genel antrenman ve alışkanlık desteği', onTap: () => _open(context, const SportsAssistantScreen())),
      _FeatureTile(icon: Icons.card_membership, title: 'Dijital üyelik kartım', subtitle: 'Üyelik durumu ve geçici QR kod', onTap: () => _open(context, const DigitalMembershipCardScreen())),
      _FeatureTile(icon: Icons.event_available_outlined, title: 'Ders ve randevu', subtitle: 'Grup dersleri ve PT randevuları', onTap: () => _open(context, const MemberCalendarScreen())),
      _FeatureTile(icon: Icons.restaurant_outlined, title: 'Beslenme takibim', subtitle: 'Öğün ve su kayıtları', onTap: () => _open(context, const MemberNutritionScreen())),
    ]),
  );
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({required this.icon, required this.title, required this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      leading: Container(
        width: 44, height: 44,
        decoration: BoxDecoration(color: AppTheme.accentSoft, borderRadius: BorderRadius.circular(14)),
        child: Icon(icon, color: AppTheme.lime),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text(subtitle, style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}

class DevelopmentCenterScreen extends StatelessWidget {
  const DevelopmentCenterScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('GELİŞİM RAPORLARIM')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _client.from('workout_logs')
        .select('performed_at,reps,set_number,exercise_id')
        .eq('member_id', _memberId)
        .order('performed_at', ascending: false)
        .limit(100)
        .then((rows) => List<Map<String, dynamic>>.from(rows)),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return const Center(child: Text('Antrenman gelişimin şu anda yüklenemiyor.'));
        final rows = snapshot.data ?? [];
        if (rows.isEmpty) return const Center(child: Padding(
          padding: EdgeInsets.all(28),
          child: Text('Henüz antrenman kaydın yok. Tamamladığın setler burada birikerek gelişimini gösterecek.', textAlign: TextAlign.center),
        ));
        final activeDays = rows.map((row) {
          final date = DateTime.tryParse(row['performed_at']?.toString() ?? '')?.toLocal();
          return date == null ? null : '${date.year}-${date.month}-${date.day}';
        }).whereType<String>().toSet().length;
        return ListView(padding: const EdgeInsets.all(16), children: [
          const Text('ANTRENMAN İSTATİSTİKLERİN', style: TextStyle(color: AppTheme.lime, fontWeight: FontWeight.w900, letterSpacing: 1)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Card(child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.calendar_month, color: AppTheme.lime),
                const SizedBox(height: 8),
                Text('$activeDays', style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900)),
                const Text('Aktif antrenman günü', style: TextStyle(color: AppTheme.muted, fontSize: 11)),
              ]),
            ))),
            const SizedBox(width: 10),
            Expanded(child: Card(child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.checklist, color: AppTheme.lime),
                const SizedBox(height: 8),
                Text('${rows.length}', style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900)),
                const Text('Son 100 kayıttaki set', style: TextStyle(color: AppTheme.muted, fontSize: 11)),
              ]),
            ))),
          ]),
          const SizedBox(height: 18),
          const Text('SON ANTRENMAN KAYITLARI', style: TextStyle(color: AppTheme.lime, fontWeight: FontWeight.w900, letterSpacing: 1)),
          const SizedBox(height: 8),
          ...rows.take(20).map((row) {
            final date = DateTime.tryParse(row['performed_at']?.toString() ?? '')?.toLocal();
            final label = date == null ? 'Tarih yok' : '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year} • ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
            return Card(child: ListTile(
              leading: const Icon(Icons.fitness_center, color: AppTheme.lime),
              title: Text('Set ${row['set_number']} • ${row['reps']} tekrar'),
              subtitle: Text(label),
            ));
          }),
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text('Bu rapor yalnızca kaydettiğin antrenman etkinliklerini gösterir; performansını başkalarıyla karşılaştırmaz.', style: TextStyle(color: AppTheme.muted, fontSize: 12)),
          ),
        ]);
      },
    ),
  );
}

class DailyActivityScreen extends StatelessWidget {
  const DailyActivityScreen({super.key});

  Future<Map<String, int>> _load() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).toUtc().toIso8601String();
    final end = DateTime(now.year, now.month, now.day + 1).toUtc().toIso8601String();
    final results = await Future.wait([
      _client.from('workout_logs').select('id').eq('member_id', _memberId).gte('performed_at', start).lt('performed_at', end),
      _client.from('water_logs').select('amount_ml').eq('member_id', _memberId).gte('logged_at', start).lt('logged_at', end),
      _client.from('meals').select('id').eq('member_id', _memberId).gte('eaten_at', start).lt('eaten_at', end),
    ]);
    final water = (results[1] as List).fold<int>(0, (sum, row) => sum + ((row['amount_ml'] as num?)?.toInt() ?? 0));
    return {'workouts': (results[0] as List).length, 'water': water, 'meals': (results[2] as List).length};
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('GÜNLÜK AKTİVİTE')),
    body: FutureBuilder<Map<String, int>>(
      future: _load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return const Center(child: Text('Günlük kayıtlar yüklenemedi.'));
        final data = snapshot.data ?? {};
        final water = data['water'] ?? 0;
        return ListView(padding: const EdgeInsets.all(18), children: [
          const Text('BUGÜN NELER YAPTIN?', style: TextStyle(color: AppTheme.lime, fontWeight: FontWeight.w900, letterSpacing: 1)),
          const SizedBox(height: 12),
          _ActivityMetric(icon: Icons.fitness_center, title: 'Antrenman seti', value: '${data['workouts'] ?? 0}', unit: 'kayıt'),
          _ActivityMetric(icon: Icons.restaurant, title: 'Öğün kaydı', value: '${data['meals'] ?? 0}', unit: 'öğün'),
          _ActivityMetric(icon: Icons.water_drop, title: 'Su takibi', value: water >= 1000 ? (water / 1000).toStringAsFixed(1) : '$water', unit: water >= 1000 ? 'litre' : 'ml'),
          const SizedBox(height: 12),
          const Text('Bu özet yalnızca uygulamaya kaydettiğin aktiviteleri gösterir.', style: TextStyle(color: AppTheme.muted, fontSize: 12)),
        ]);
      },
    ),
  );
}

class _ActivityMetric extends StatelessWidget {
  const _ActivityMetric({required this.icon, required this.title, required this.value, required this.unit});
  final IconData icon;
  final String title, value, unit;
  @override
  Widget build(BuildContext context) => Card(child: ListTile(
    leading: Icon(icon, color: AppTheme.lime, size: 28),
    title: Text(title),
    subtitle: Text(value, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900)),
    trailing: Text(unit, style: const TextStyle(color: AppTheme.muted)),
  ));
}

class MemberAchievementsScreen extends StatefulWidget {
  const MemberAchievementsScreen({super.key});
  @override
  State<MemberAchievementsScreen> createState() => _MemberAchievementsScreenState();
}

class _MemberAchievementsScreenState extends State<MemberAchievementsScreen> {
  late Future<List<Map<String, dynamic>>> _achievements;
  @override
  void initState() { super.initState(); _achievements = _load(); }

  Future<List<Map<String, dynamic>>> _load() async {
    await _client.rpc('evaluate_member_achievements');
    final definitions = await _client.from('achievement_definitions')
      .select('achievement_key,title,description,icon_name,threshold,metric')
      .eq('active', true).order('threshold');
    final awards = await _client.from('member_achievements')
      .select('achievement_key,awarded_at,evidence_count')
      .eq('member_id', _memberId);
    final byKey = {for (final row in awards) row['achievement_key'] as String: row};
    return List<Map<String, dynamic>>.from(definitions).map((row) => {
      ...Map<String, dynamic>.from(row),
      'award': byKey[row['achievement_key']],
    }).toList();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('BAŞARILARIM')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _achievements,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Rozetler yüklenemedi.'),
          TextButton(onPressed: () => setState(() => _achievements = _load()), child: const Text('Tekrar dene')),
        ]));
        final rows = snapshot.data ?? [];
        return ListView(padding: const EdgeInsets.all(16), children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: AppTheme.panel, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppTheme.surfaceBorder)),
            child: Text('${rows.where((r) => r['award'] != null).length} / ${rows.length} rozet kazandın', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          ),
          const SizedBox(height: 14),
          ...rows.map((row) {
            final earned = row['award'] != null;
            return Card(child: ListTile(
              leading: CircleAvatar(
                backgroundColor: earned ? AppTheme.accentSoft : AppTheme.panelRaised,
                child: Icon(earned ? Icons.emoji_events : Icons.lock_outline, color: earned ? AppTheme.lime : AppTheme.muted),
              ),
              title: Text(row['title'] as String, style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(row['description'] as String),
              trailing: Icon(earned ? Icons.check_circle : Icons.lock_outline, color: earned ? AppTheme.success : AppTheme.muted),
            ));
          }),
        ]);
      },
    ),
  );
}

class DigitalMembershipCardScreen extends StatefulWidget {
  const DigitalMembershipCardScreen({super.key});
  @override
  State<DigitalMembershipCardScreen> createState() => _DigitalMembershipCardScreenState();
}

class _DigitalMembershipCardScreenState extends State<DigitalMembershipCardScreen> {
  String? _token;
  bool _busy = false;
  String? _error;
  Timer? _qrExpiryTimer;
  late Future<Map<String, dynamic>?> _membership;

  @override
  void initState() {
    super.initState();
    _membership = _loadMembership();
  }

  @override
  void dispose() {
    _qrExpiryTimer?.cancel();
    super.dispose();
  }

  Future<Map<String, dynamic>?> _loadMembership() async {
    final now = DateTime.now().toUtc().toIso8601String();
    return _client.from('memberships').select('starts_at,ends_at,status,membership_packages(name)')
      .eq('member_id', _memberId).eq('status', 'active').lte('starts_at', now)
      .gt('ends_at', now).order('ends_at', ascending: false).limit(1).maybeSingle();
  }

  Future<void> _createQr() async {
    setState(() { _busy = true; _error = null; _token = null; });
    try {
      final response = await _client.functions.invoke('qr-gateway', body: {'action': 'create'});
      final data = response.data;
      if (response.status != 200 || data is! Map || data['token'] is! String) throw StateError('QR oluşturulamadı.');
      if (mounted) {
        _qrExpiryTimer?.cancel();
        setState(() => _token = data['token'] as String);
        _qrExpiryTimer = Timer(const Duration(seconds: 30), () {
          if (mounted) setState(() => _token = null);
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'QR oluşturulamadı. Aktif üyeliğini ve bağlantını kontrol et.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('DİJİTAL ÜYELİK KARTI')),
    body: FutureBuilder<Map<String, dynamic>?>(
      future: _membership,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        final membership = snapshot.data;
        final pack = membership?['membership_packages'] as Map? ?? {};
        final end = DateTime.tryParse(membership?['ends_at']?.toString() ?? '')?.toLocal();
        final date = end == null ? '—' : '${end.day.toString().padLeft(2, '0')}.${end.month.toString().padLeft(2, '0')}.${end.year}';
        return ListView(padding: const EdgeInsets.all(18), children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF293D51), Color(0xFF101827)]),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: AppTheme.lime.withValues(alpha: .5)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [Icon(Icons.bolt, color: AppTheme.lime), SizedBox(width: 8), Text('H2H FITNESS', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.1))]),
              const SizedBox(height: 26),
              Text(pack['name']?.toString() ?? 'Üyelik kartı', style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900)),
              const SizedBox(height: 6),
              Text(membership == null ? 'Aktif üyelik bulunamadı' : 'Aktif üyelik • Son gün: $date', style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 20),
              const Text('QR KODUN', style: TextStyle(color: AppTheme.lime, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
              const SizedBox(height: 10),
              if (_token != null) Center(child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                child: QrImageView(data: _token!, size: 190, backgroundColor: Colors.white),
              )) else const Text('Giriş kodunu yalnızca salona giriş yaparken oluştur.', style: TextStyle(color: Colors.white70)),
              const SizedBox(height: 16),
              SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: _busy || membership == null ? null : _createQr,
                icon: const Icon(Icons.qr_code_2),
                label: Text(_busy ? 'Oluşturuluyor…' : '30 SANİYELİK GİRİŞ QR KODU OLUŞTUR'),
              )),
              if (_token != null) const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Güvenlik için bu kod 30 saniye geçerlidir ve tek kullanımlıktır.', style: TextStyle(color: Colors.white70, fontSize: 11)),
              ),
              if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: AppTheme.danger))),
            ]),
          ),
        ]);
      },
    ),
  );
}

class SportsAssistantScreen extends StatefulWidget {
  const SportsAssistantScreen({super.key});
  @override
  State<SportsAssistantScreen> createState() => _SportsAssistantScreenState();
}

class _SportsAssistantScreenState extends State<SportsAssistantScreen> {
  final _message = TextEditingController();
  bool _busy = false;
  String? _answer;
  String? _error;

  @override
  void dispose() { _message.dispose(); super.dispose(); }

  Future<void> _ask() async {
    final prompt = _message.text.trim();
    if (prompt.isEmpty || prompt.length > 1200) {
      setState(() => _error = 'Mesajını yaz (en fazla 1200 karakter).');
      return;
    }
    setState(() { _busy = true; _error = null; _answer = null; });
    try {
      final response = await _client.functions.invoke('sports-assistant', body: {'message': prompt});
      final data = response.data;
      if (response.status != 200 || data is! Map || data['answer'] is! String) {
        throw StateError(data is Map ? (data['error']?.toString() ?? 'Asistan şu anda kullanılamıyor.') : 'Asistan şu anda kullanılamıyor.');
      }
      if (mounted) setState(() => _answer = data['answer'] as String);
    } catch (error) {
      if (mounted) setState(() => _error = error is StateError
          ? error.message.toString()
          : 'Asistan şu anda kullanılamıyor. Sunucu AI yapılandırmasını kontrol edin.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('AI SPOR ASİSTANI')),
    body: ListView(padding: const EdgeInsets.all(18), children: [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: AppTheme.panel, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppTheme.surfaceBorder)),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.auto_awesome, color: AppTheme.lime, size: 30),
          SizedBox(height: 10),
          Text('Antrenman yolculuğunda yanında.', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          SizedBox(height: 6),
          Text('Genel egzersiz bilgisi, alışkanlık oluşturma ve antrenman planını anlama konularında yardımcı olur. Sağlık teşhisi veya tedavi önerisi vermez.', style: TextStyle(color: AppTheme.muted)),
        ]),
      ),
      const SizedBox(height: 16),
      TextField(controller: _message, maxLength: 1200, maxLines: 4, decoration: const InputDecoration(hintText: 'Örneğin: Antrenman öncesi ısınmayı nasıl planlayabilirim?')),
      const SizedBox(height: 10),
      const Text('Lütfen buraya sağlık raporu, tanı veya özel nitelikli sağlık bilgisi yazma.', style: TextStyle(color: AppTheme.muted, fontSize: 11)),
      const SizedBox(height: 12),
      FilledButton.icon(onPressed: _busy ? null : _ask, icon: const Icon(Icons.send), label: Text(_busy ? 'Yanıt hazırlanıyor…' : 'ASİSTANA SOR')),
      if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: AppTheme.danger))),
      if (_answer != null) Card(margin: const EdgeInsets.only(top: 16), child: Padding(padding: const EdgeInsets.all(18), child: SelectableText(_answer!, style: const TextStyle(height: 1.5)))),
    ]),
  );
}
