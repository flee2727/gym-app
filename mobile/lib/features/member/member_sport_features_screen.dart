import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/settled_dialog.dart';
import 'workout_history_data.dart';
import 'member_calendar_screen.dart';
import 'member_nutrition_screen.dart';
import 'member_strength_league_screen.dart';
import 'health_activity_service.dart';
import 'health_activity_ring.dart';
import 'activity_sharing_screen.dart';
import 'membership_summary_card.dart';
import '../../core/widgets/premium_widgets.dart';

final _client = Supabase.instance.client;
String get _memberId => _client.auth.currentUser!.id;

class MemberGrowthHubScreen extends StatefulWidget {
  const MemberGrowthHubScreen({super.key});

  @override
  State<MemberGrowthHubScreen> createState() => _MemberGrowthHubScreenState();
}

class _MemberGrowthHubScreenState extends State<MemberGrowthHubScreen> {
  late final Future<bool> _hasPtAssignment = _loadPtAssignment();

  Future<bool> _loadPtAssignment() =>
      _client.rpc<bool>('member_has_active_pt', params: {'target_member': _memberId});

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
          gradient: const LinearGradient(colors: [AppTheme.panelRaised, AppTheme.canvas]),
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
      _FeatureTile(icon: Icons.groups_outlined, title: 'H2H Güç Ligi', subtitle: 'Salon etkinlikleri ve topluluk', onTap: () => _open(context, const MemberStrengthLeagueScreen())),
      _FeatureTile(icon: Icons.today_outlined, title: 'Günlük aktivite', subtitle: 'Bugünkü antrenman ve aktivite kayıtları', onTap: () => _open(context, const DailyActivityScreen())),
      FutureBuilder<bool>(
        future: _hasPtAssignment,
        builder: (context, snapshot) {
          if (snapshot.data != true) return const SizedBox.shrink();
          return Column(children: [
            _FeatureTile(icon: Icons.auto_awesome, title: 'PT AI spor asistanı',
              subtitle: 'Sana atanmış PT programına göre antrenman desteği',
              onTap: () => _open(context, const SportsAssistantScreen())),
            _FeatureTile(icon: Icons.restaurant_outlined, title: 'Beslenme takibim',
              subtitle: 'Öğün ve su kayıtları',
              onTap: () => _open(context, const MemberNutritionScreen())),
          ]);
        },
      ),
      _FeatureTile(icon: Icons.card_membership, title: 'Üyelik kartım', subtitle: 'Paketin ve üyelik geçerlilik tarihin', onTap: () => _open(context, const DigitalMembershipCardScreen())),
      _FeatureTile(icon: Icons.event_available_outlined, title: 'Ders ve randevu', subtitle: 'Grup dersleri ve PT randevuları', onTap: () => _open(context, const MemberCalendarScreen())),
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

String _historyTime(Object? raw) {
  final value = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
  if (value == null) return '';
  return '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
}

class DevelopmentCenterScreen extends StatelessWidget {
  const DevelopmentCenterScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('GELİŞİM RAPORLARIM')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _client.from('workout_logs')
        .select('id,performed_at,reps,set_number,exercise_id,exercises(name,muscle_group),workout_items(exercises(name,muscle_group))')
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
        final days = groupWorkoutHistory(rows);
        return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
          Text('Antrenman geçmişi', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text('Kaydettiğin hareketler ve tarihleri', style: TextStyle(color: AppTheme.muted)),
          const SizedBox(height: 20),
          for (final day in days.entries) ...[
            Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(day.key, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
            Card(margin: EdgeInsets.zero, child: Column(children: [
              for (final sets in day.value.values) ...[
                ExpansionTile(
                  leading: const CircleAvatar(backgroundColor: AppTheme.panelRaised, child: Icon(Icons.fitness_center)),
                  title: Text(workoutExercise(sets.first)['name']?.toString() ?? 'Hareket adı bulunamadı', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(workoutSetSummary(sets)),
                  children: [for(final row in sets) ListTile(dense:true,title:Text('${row['reps']} tekrar'),subtitle:Text(_historyTime(row['performed_at'])))],
                ),
              ],
            ])),
            const SizedBox(height: 18),
          ],
        ]);
      },
    ),
  );
}

class DailyActivityScreen extends StatefulWidget {
  const DailyActivityScreen({super.key});

  @override
  State<DailyActivityScreen> createState() => _DailyActivityScreenState();
}

class _DailyActivityScreenState extends State<DailyActivityScreen> with WidgetsBindingObserver {
  late Future<Map<String, int>> _activity;
  bool _healthConnected = false;
  bool _connecting = false;
  HealthActivitySummary? _healthSummary;
  String? _healthError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _activity = _load();
    _restoreHealth();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_connecting) _restoreHealth();
  }

  Future<void> _restoreHealth() async {
    if (_connecting || !mounted) return;
    setState(() => _connecting = true);
    try {
      final service = HealthActivityService.instance;
      final granted = await service.hasReadAccess(accountId: _memberId);
      if (!mounted) return;
      if (granted == true || (granted == null && service.isAppleHealth)) {
        setState(() { _healthConnected = true; _healthError = null; });
        final summary = await service.readToday(accountId: _memberId);
        if (mounted) setState(() => _healthSummary = summary);
      } else if (granted == false) {
        setState(() { _healthConnected = false; _healthSummary = null; _healthError = null; });
      }
    } catch (_) {
      if (mounted) setState(() {
        _healthSummary = null;
        _healthError = 'Sağlık verileri hemen yenilenemedi. Tekrar deneyebilirsin.';
      });
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  Future<Map<String, int>> _load() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).toUtc().toIso8601String();
    final end = DateTime(now.year, now.month, now.day + 1).toUtc().toIso8601String();
    final workouts = await _client.from('workout_logs').select('id')
        .eq('member_id', _memberId).gte('performed_at', start).lt('performed_at', end);
    if (!await _client.rpc<bool>('member_has_active_pt', params: {'target_member': _memberId})) {
      return {'workouts': workouts.length};
    }
    final results = await Future.wait([
      _client.from('water_logs').select('amount_ml').eq('member_id', _memberId).gte('logged_at', start).lt('logged_at', end),
      _client.from('meals').select('id').eq('member_id', _memberId).gte('eaten_at', start).lt('eaten_at', end),
    ]);
    final water = results[0].fold<int>(0, (sum, row) => sum + (row['amount_ml'] as num).toInt());
    return {'workouts': workouts.length, 'water': water, 'meals': results[1].length};
  }

  Future<void> _connectHealth() async {
    if (_connecting) return;
    final service = HealthActivityService.instance;
    final selected = await service.selectedReadings(accountId: _memberId);
    if (!mounted) return;
    final draft = Set<ActivityReading>.of(selected);
    if (draft.isEmpty) draft.add(ActivityReading.steps);
    final chosen = await showDialog<Set<ActivityReading>>(context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, update) => AlertDialog(
        title: const Text('Sağlık verisi izinleri'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Yalnızca görmek istediğin verileri seç. Okuma isteğe bağlıdır.'),
            for (final reading in ActivityReading.values)
              CheckboxListTile(contentPadding: EdgeInsets.zero, title: Text(reading.label),
                value: draft.contains(reading), onChanged: (on) => update(() {
                  if (on == true) { draft.add(reading); } else { draft.remove(reading); }
                })),
          ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, draft), child: const Text('Kaydet')),
        ],
      )));
    if (!mounted || chosen == null) return;
    setState(() { _connecting = true; _healthError = null; _healthSummary = null; });
    try {
      final granted = await service.requestReadAccess(accountId: _memberId, readings: chosen);
      if (!mounted) return;
      setState(() => _healthConnected = granted);
      if (!granted) {
        if (chosen.isNotEmpty) setState(() => _healthError = 'Seçilen sağlık verilerine okuma izni verilmedi.');
        return;
      }
      final summary = await service.readToday(accountId: _memberId);
      if (mounted) setState(() => _healthSummary = summary);
    } catch (_) {
      if (mounted) setState(() => _healthError = 'Sağlık bağlantısı kurulamadı. Cihaz izinlerini kontrol et.');
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  Future<void> _refreshHealth() => _restoreHealth();


  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('GÜNLÜK AKTİVİTE')),
    body: ListView(padding: const EdgeInsets.all(18), children: [
          const Text('CİHAZ AKTİVİTESİ', style: TextStyle(color: AppTheme.lime, fontWeight: FontWeight.w900, letterSpacing: 1)),
          const SizedBox(height: 10),
          Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.health_and_safety_outlined, color: AppTheme.lime),
                const SizedBox(width: 9),
                const Expanded(child: Text('Health Connect / Apple Sağlık', style: TextStyle(fontWeight: FontWeight.w900))),
                if (_healthConnected) IconButton(onPressed: _connecting ? null : _refreshHealth, icon: const Icon(Icons.refresh)),
              ]),
              const SizedBox(height: 6),
              if (!HealthActivityService.instance.isSupported) ...[
                const Text('Cihaz sağlık bağlantısı yalnızca desteklenen Android ve iOS cihazlarda kullanılabilir.'),
              ] else if (!_healthConnected) ...[
                const Text('Cihazındaki sağlık uygulamasından adım, mesafe, nabız, uyku ve antrenman kayıtlarını seçerek görüntüle.', style: TextStyle(color: AppTheme.muted, fontSize: 12, height: 1.4)),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _connecting ? null : _connectHealth,
                  icon: _connecting ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.link),
                  label: Text(_connecting ? 'Bağlanıyor…' : 'Sağlık uygulamasını bağla'),
                ),
              ] else ...[
                if (HealthActivityService.instance.isAppleHealth) const Text('Apple Sağlık kurulumu tamamlandı. Okuma izinlerini cihazındaki Sağlık ayarlarından yönetebilirsin.'),
                HealthActivityRing(
                  steps: _healthSummary?.steps,
                  distanceMeters: _healthSummary?.distanceMeters,
                  restingHeartRate: _healthSummary?.restingHeartRate,
                  heartRate: _healthSummary?.heartRate,
                  sleepMinutes: _healthSummary?.sleepMinutes,
                  workoutAt: _healthSummary?.workoutAt,
                  measuredAt: _healthSummary?.measuredAt,
                  refreshing: _connecting,
                ),
                OutlinedButton.icon(
                  onPressed: _connecting ? null : _connectHealth,
                  icon: const Icon(Icons.tune),
                  label: const Text('Okuma izinlerini düzenle'),
                ),
                TextButton(onPressed:_connecting?null:() async {
                  final account=_memberId;
                  await HealthActivityService.instance.disconnect(accountId:account);
                  if(mounted) setState((){_healthConnected=false;_healthSummary=null;_healthError=null;});
                },child:const Text('Bağlantıyı kes')),

              ],
              if (_healthError != null) Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(_healthError!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
              ),
              const SizedBox(height: 6),
              const Text('Veriler cihazından okunur. Paylaşımı ayrıca açmadığın sürece sunucuya gönderilmez.', style: TextStyle(color: AppTheme.muted, fontSize: 11, height: 1.4)),
              OutlinedButton.icon(onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>ActivitySharingScreen(steps:_healthSummary?.steps,measuredAt:_healthSummary?.measuredAt))),icon:const Icon(Icons.privacy_tip_outlined),label:const Text('Aktivite paylaşımı ve gizlilik')),
            ]),
          )),
          const SizedBox(height: 18),
          const Text('UYGULAMA KAYITLARIN', style: TextStyle(color: AppTheme.lime, fontWeight: FontWeight.w900, letterSpacing: 1)),
          const SizedBox(height: 10),
          FutureBuilder<Map<String, int>>(
            future: _activity,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) return const LinearProgressIndicator();
              if (snapshot.hasError) return Card(child: ListTile(title: const Text('Günlük kayıtlar yüklenemedi.'), trailing: IconButton(onPressed: () => setState(() => _activity = _load()), icon: const Icon(Icons.refresh))));
              final data = snapshot.data ?? {};
              final water = data['water'] ?? 0;
              return Column(children: [
                _ActivityMetric(icon: Icons.fitness_center, title: 'Antrenman kaydı', value: '${data['workouts'] ?? 0}', unit: 'kayıt'),
                if (data.containsKey('meals'))
                  _ActivityMetric(icon: Icons.restaurant, title: 'Öğün kaydı', value: '${data['meals'] ?? 0}', unit: 'öğün'),
                if (data.containsKey('water'))
                  _ActivityMetric(icon: Icons.water_drop, title: 'Su takibi', value: water >= 1000 ? (water / 1000).toStringAsFixed(1) : '$water', unit: water >= 1000 ? 'litre' : 'ml'),
              ]);
            },
          ),
        ]),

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
              onTap: earned ? () => showSettledDialog<void>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  icon: Icon(Icons.emoji_events_outlined, color: Theme.of(dialogContext).colorScheme.primary, size: 36),
                  title: Text(row['title'] as String),
                  content: SingleChildScrollView(child: Text(row['description'] as String)),
                  actions: [
                    TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Kapat')),
                  ],
                ),
              ) : null,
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
  late Future<Map<String, dynamic>?> _membership;

  @override
  void initState() {
    super.initState();
    _membership = _loadMembership();
  }

  Future<Map<String, dynamic>?> _loadMembership() async {
    final now = DateTime.now().toUtc().toIso8601String();
    return _client.from('memberships').select('starts_at,ends_at,status,membership_packages(name)')
      .eq('member_id', _memberId).eq('status', 'active').lte('starts_at', now)
      .gt('ends_at', now).order('ends_at', ascending: false).limit(1).maybeSingle();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('DİJİTAL ÜYELİK KARTI'), actions: [IconButton(tooltip: 'Yenile', onPressed: () => setState(() => _membership = _loadMembership()), icon: const Icon(Icons.refresh))]),
    body: FutureBuilder<Map<String, dynamic>?>(
      future: _membership,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: TextButton(onPressed: () => setState(() => _membership = _loadMembership()), child: const Text('Üyelik yüklenemedi. Tekrar dene')));
        final membership = snapshot.data;
        final pack = membership?['membership_packages'] as Map? ?? {};
        final end = DateTime.tryParse(membership?['ends_at']?.toString() ?? '');
        final start = DateTime.tryParse(membership?['starts_at']?.toString() ?? '');
        return ListView(padding: const EdgeInsets.all(18), children: [
          MembershipSummaryCard(
            title: pack['name']?.toString() ?? 'Üyelik kartı',
            status: membership?['status']?.toString(), start: start, end: end,
          ),
          if (start != null) Padding(padding: const EdgeInsets.only(top: 12),
            child: Text('Başlangıç: ${start.toLocal().day.toString().padLeft(2,'0')}.${start.toLocal().month.toString().padLeft(2,'0')}.${start.toLocal().year}', style: Theme.of(context).textTheme.bodySmall)),
          const SizedBox(height: 12),
          const Text('Salona giriş ve çıkış işlemlerini ana sayfadan yapabilirsin.', style: TextStyle(color: AppTheme.muted)),
        ]);
      },
    ),
  );
}

class SportsAssistantScreen extends StatefulWidget {
 const SportsAssistantScreen({super.key});
 @override State<SportsAssistantScreen> createState()=>_SportsAssistantScreenState();
}
class _SportsAssistantScreenState extends State<SportsAssistantScreen>{
 final _message=TextEditingController(); final _chatScroll = ScrollController(); final List<Map<String,String>> _conversation=[];bool _busy=false;String? _error;
 @override void dispose(){_message.dispose();_chatScroll.dispose();super.dispose();}
 void _bottom() { WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted && _chatScroll.hasClients) _chatScroll.animateTo(_chatScroll.position.maxScrollExtent, duration: const Duration(milliseconds: 230), curve: Curves.easeOut); }); }
 Future<void> _ask([String? suggested])async{
  if (_busy) return;
  final prompt=(suggested??_message.text).trim();
  if(prompt.isEmpty||prompt.length>1200){setState(()=>_error='Mesajını yaz (en fazla 1200 karakter).');return;}
  try {
    final permission=await _client.from('ai_transfer_permissions').select('accepted').eq('user_id',_memberId).eq('notice_version','v1').maybeSingle();
    if(!mounted)return;
    if(permission?['accepted']!=true){setState(()=>_error='AI kullanmak için Profil > AI veri aktarım izni bölümünden izin ver.');return;}
  } catch (_) {
    if(mounted)setState(()=>_error='AI izin durumu kontrol edilemedi.');
    return;
  }
  setState((){_busy=true;_error=null;_conversation.add({'role':'user','text':prompt});_message.clear();});
  _bottom();
  try{final response=await _client.functions.invoke('sports-assistant',body:{'message':prompt});final data=response.data;
   if(response.status!=200||data is! Map||data['answer'] is! String)throw StateError(data is Map?(data['error']?.toString()??'Asistan şu anda kullanılamıyor.'):'Asistan şu anda kullanılamıyor.');
   if(mounted)setState(()=>_conversation.add({'role':'assistant','text':data['answer'] as String}));
  }catch(error){if(mounted)setState(()=>_error=error is StateError?error.message.toString():'Asistan şu anda kullanılamıyor. Sunucu AI yapılandırmasını kontrol edin.');}
  finally{if(mounted){setState(()=>_busy=false); _bottom();}}
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('H2H AI ASİSTAN')),body:Column(children:[
  Expanded(child:ListView(controller: _chatScroll, padding:const EdgeInsets.fromLTRB(18,14,18,18),children:[
   if (_conversation.isEmpty) Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(color:AppTheme.panel,border:Border.all(color:AppTheme.surfaceBorder),borderRadius:BorderRadius.circular(AppTheme.radiusCard)),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Icon(Icons.auto_awesome,color:AppTheme.lime,size:28),SizedBox(height:10),Text('Antrenman yolculuğunda akıllı yardımcın.',style:TextStyle(fontSize:19,fontWeight:FontWeight.w900)),SizedBox(height:6),
    Text('Programındaki hareketleri anlamana, ısınma ve dinlenme alışkanlıklarına, dengeli beslenme hakkında genel bilgi edinmene yardımcı olur.',style:TextStyle(color:AppTheme.muted,height:1.4,fontSize:12)),
   ])),
   if(_conversation.isEmpty)...[
    const SizedBox(height:18),const Text('NEREDEN BAŞLAYALIM?',style:TextStyle(color:AppTheme.lime,fontWeight:FontWeight.w900,fontSize:11,letterSpacing:1.2)),
    ...['Antrenman öncesi nasıl ısınmalıyım?','Programımdaki hareketleri nasıl doğru öğrenebilirim?','Dinlenme gününde neler yapabilirim?','Dengeli beslenme için temel öneriler verir misin?'].map((q)=>Align(alignment:Alignment.centerLeft,child:ActionChip(avatar:const Icon(Icons.chat_bubble_outline,size:16),label:Text(q),onPressed:_busy?null:()=>_ask(q)))),
   ],
   ..._conversation.map((m) {
     final mine = m['role'] == 'user';
     return Padding(
       padding: const EdgeInsets.only(bottom: 14),
       child: Row(
         crossAxisAlignment: CrossAxisAlignment.start,
         mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
         children: [
           if (!mine) ...[
             const CircleAvatar(radius: 17, backgroundColor: AppTheme.panelRaised, child: Icon(Icons.auto_awesome, size: 17)),
             const SizedBox(width: 8),
           ],
           Flexible(child: Container(
             constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .78),
             padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
             decoration: BoxDecoration(
               color: mine ? AppTheme.accentSoft : AppTheme.panelRaised,
               border: Border.all(color: AppTheme.surfaceBorder),
               borderRadius: BorderRadius.only(
                 topLeft: Radius.circular(mine ? 18 : 5), topRight: Radius.circular(mine ? 5 : 18),
                 bottomLeft: const Radius.circular(18), bottomRight: const Radius.circular(18),
               ),
             ),
             child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
               Text(mine ? 'Sen' : 'H2H Asistan', style: TextStyle(color: mine ? AppTheme.accent : AppTheme.muted, fontSize: 11, fontWeight: FontWeight.w700)),
               const SizedBox(height: 5),
               SelectableText(m['text'] ?? '', style: TextStyle(color: mine ? AppTheme.accent : AppTheme.ink, height: 1.55, fontSize: 15)),
             ]),
           )),
         ],
       ),
     );
   }),
   if(_busy)const Padding(padding:EdgeInsets.all(14),child:Row(children:[SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)),SizedBox(width:10),Text('Asistan yanıt hazırlıyor…',style:TextStyle(color:AppTheme.muted))])),
   if(_error!=null)Padding(padding:const EdgeInsets.only(top:12),child:Text(_error!,style:const TextStyle(color:AppTheme.danger))),
   const SizedBox(height:12),const Text('AI genel bilgilendirme sunar; teşhis, tedavi veya kişisel sağlık önerisi vermez. Sağlık raporu veya özel sağlık bilgisi paylaşma.',style:TextStyle(color:AppTheme.muted,fontSize:11,height:1.4)),
  ])),
  SafeArea(top:false,child:Padding(padding:const EdgeInsets.fromLTRB(14,8,14,12),child:Row(crossAxisAlignment:CrossAxisAlignment.end,children:[
   Expanded(child:TextField(controller:_message,maxLength:1200,minLines:1,maxLines:4,decoration:const InputDecoration(hintText:'Asistanına bir şey sor…',counterText:''),onSubmitted:_busy?null:(_)=>_ask())),
   const SizedBox(width:8),IconButton.filled(onPressed:_busy?null:()=>_ask(),icon:const Icon(Icons.send_rounded),tooltip:'Gönder'),
  ]))),
 ]));
}
class MovementLibraryScreen extends StatefulWidget {
 const MovementLibraryScreen({super.key});
 @override
 State<MovementLibraryScreen> createState() => _MovementLibraryScreenState();
}

class _MovementLibraryScreenState extends State<MovementLibraryScreen> {
 final _client = Supabase.instance.client;
 final _search = TextEditingController();
 late Future<List<Map<String, dynamic>>> _exercises;
 late Future<List<Map<String, dynamic>>> _todayLogs;
 String _category = 'Tümü';
 bool _saving = false;

 static const _categories = [
  'Tümü','Göğüs','Sırt','Omuz','Bacak','Kalça','Kol','Karın','Kardiyo','Diğer'
 ];

 @override
 void initState() {
  super.initState();
  _load();
  _search.addListener(() { if (mounted) setState(() {}); });
 }

 void _load() {
  _exercises = _client.from('exercises')
   .select('id,name,muscle_group,instructions')
   .order('muscle_group').order('name')
   .then((rows) => List<Map<String, dynamic>>.from(rows));
  _todayLogs = _loadTodayLogs();
 }

 Future<List<Map<String, dynamic>>> _loadTodayLogs() async {
  // The exercise catalogue can be previewed before an auth session exists.
  // In that state there are no personal workout logs to request.
  final uid = _client.auth.currentUser?.id;
  if (uid == null) return <Map<String, dynamic>>[];
  final now = DateTime.now();
  final start = DateTime(now.year, now.month, now.day).toUtc();
  final end = DateTime(now.year, now.month, now.day + 1).toUtc();
  final rows = await _client.from('workout_logs')
   .select('id,set_number,reps,weight,performed_at,exercises(name,muscle_group),workout_items(exercises(name,muscle_group))')
   .eq('member_id', uid)
   .gte('performed_at', start.toIso8601String())
   .lt('performed_at', end.toIso8601String())
   .order('performed_at', ascending: false)
   .limit(250);
  return List<Map<String, dynamic>>.from(rows);
 }

 String _categoryOf(String raw) {
  final value = raw.toLowerCase();
  if (value.contains('göğüs')) return 'Göğüs';
  if (value.contains('sırt')) return 'Sırt';
  if (value.contains('omuz')) return 'Omuz';
  if (value.contains('bacak') || value.contains('baldır')) return 'Bacak';
  if (value.contains('kalça')) return 'Kalça';
  if (value.contains('kol') || value.contains('ön kol') || value.contains('arka kol') || value.contains('kavrama')) return 'Kol';
  if (value.contains('karın') || value.contains('gövde')) return 'Karın';
  if (value.contains('kardiyo')) return 'Kardiyo';
  return 'Diğer';
 }

 List<Map<String, dynamic>> _filtered(List<Map<String, dynamic>> rows) {
  final term = _search.text.trim().toLowerCase();
  return rows.where((row) {
   final group = row['muscle_group']?.toString() ?? '';
   final matchesCategory = _category == 'Tümü' || _categoryOf(group) == _category;
   final text = '${row['name']} $group ${row['instructions'] ?? ''}'.toLowerCase();
   return matchesCategory && (term.isEmpty || text.contains(term));
  }).toList();
 }

 Future<void> _addExercise(Map<String, dynamic> exercise) async {
  if (_client.auth.currentUser == null || _saving) return;
  final sets = TextEditingController();
  final reps = TextEditingController();
  final weight = TextEditingController(text: '0');
  final form = GlobalKey<FormState>();
  final result = await showSettledDialog<bool>(context: context, builder: (ctx) => AlertDialog(
   title: Text('${exercise['name']} • Bugünkü antrenman'),
   scrollable: true,
   content: Form(key: form, child: Column(mainAxisSize: MainAxisSize.min, children: [
    TextFormField(controller: sets, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Set sayısı'), validator: (v) { final n = int.tryParse(v ?? ''); return n == null || n < 1 || n > 20 ? '1–20 arasında gir' : null; }),
    TextFormField(controller: reps, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Her sette tekrar'), validator: (v) { final n = int.tryParse(v ?? ''); return n == null || n < 0 || n > 500 ? 'Geçerli tekrar gir' : null; }),
    TextFormField(controller: weight, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Ağırlık (kg) • isteğe bağlı'), validator: (v) { final n = double.tryParse((v ?? '0').replaceAll(',', '.')); return n == null || n < 0 ? 'Geçerli değer gir' : null; }),
   ])),
   actions: [
    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
    FilledButton(onPressed: () { if (form.currentState!.validate()) Navigator.pop(ctx, true); }, child: const Text('Bugüne ekle')),
   ],
  ));
  if (result == true && mounted) {
   setState(() => _saving = true);
   try {
    final uid = _client.auth.currentUser!.id;
    final count = int.parse(sets.text);
    final repCount = int.parse(reps.text);
    final load = double.parse(weight.text.replaceAll(',', '.'));
    final timestamp = DateTime.now().toUtc().toIso8601String();
    final entries = List.generate(count, (index) => {
     'member_id': uid,
     'workout_item_id': null,
     'exercise_id': exercise['id'],
     'set_number': index + 1,
     'reps': repCount,
     'weight': load,
     'performed_at': timestamp,
    });
    await _client.from('workout_logs').insert(entries);
    if (!mounted) return;
    setState(() { _todayLogs = _loadTodayLogs(); });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${exercise['name']} bugünkü antrenmanına eklendi.')));
   } catch (_) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Hareket kaydedilemedi. Bağlantını ve üyelik oturumunu kontrol et.')));
   } finally {
    if (mounted) setState(() => _saving = false);
   }
  }
  sets.dispose(); reps.dispose(); weight.dispose();
 }

 @override
 void dispose() { _search.dispose(); super.dispose(); }

 Future<void> _showExercise(Map<String, dynamic> exercise) async {
  final name = exercise['name']?.toString() ?? 'Hareket';
  final group = exercise['muscle_group']?.toString() ?? '';
  final description = exercise['instructions']?.toString() ?? '';
  final canRecord = _client.auth.currentUser != null && !_saving;
  final add = await showModalBottomSheet<bool>(
    context: context, isScrollControlled: true, useSafeArea: true,
    builder: (ctx) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        GymEditorialBanner(title: name, subtitle: group, catalogue: true),
        const SizedBox(height: 18),
        Text('Hareket bilgisi', style: Theme.of(ctx).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(description.trim().isEmpty ? 'Bu hareket için açıklama henüz eklenmemiş.' : description, style: Theme.of(ctx).textTheme.bodyLarge),
        if (canRecord) ...[
          const SizedBox(height: 20),
          FilledButton.icon(onPressed: () => Navigator.pop(ctx, true), icon: const Icon(Icons.add_rounded), label: const Text('Antrenmana ekle')),
        ],
      ]),
    ),
  );
  if (add == true && mounted && _client.auth.currentUser != null) await _addExercise(exercise);
 }

 Widget _logsPanel() => FutureBuilder<List<Map<String, dynamic>>>(future: _todayLogs, builder: (context, logs) {
  if (logs.connectionState != ConnectionState.done) return const LinearProgressIndicator();
  if (logs.hasError) return ListTile(title: const Text('Bugünkü kayıtlar yüklenemedi.'), trailing: IconButton(onPressed: () => setState(() => _todayLogs = _loadTodayLogs()), icon: const Icon(Icons.refresh)));
  final entries = logs.data ?? [];
  final grouped = <String, List<Map<String, dynamic>>>{};
  for (final row in entries) {
    final exercise = workoutExercise(row);
    final name = exercise['name']?.toString() ?? 'Hareket';
    grouped.putIfAbsent(name, () => []).add(row);
  }
  return Card(child: ExpansionTile(
    leading: const Icon(Icons.history_rounded, color: AppTheme.orange),
    title: const Text('Bugünkü antrenmanım'),
    subtitle: Text('${grouped.length} hareket • ${entries.length} kayıt'),
    children: [
      if (entries.isEmpty) const Padding(padding: EdgeInsets.all(14), child: Text('Bugün henüz kayıt yok.')),
      ...grouped.entries.map((entry) => ListTile(
        leading: const Icon(Icons.check_circle_outline, color: AppTheme.success),
        title: Text(entry.key),
        subtitle: Text('${entry.value.length} set • ${entry.value.map((r) => r['reps']).join('/')} tekrar • ${entry.value.first['weight']} kg'),
      )),
    ],
  ));
 });

 @override
 Widget build(BuildContext context) => Scaffold(
  appBar: AppBar(title: const Text('Hareket kütüphanesi', maxLines: 1, overflow: TextOverflow.ellipsis), actions: [
   IconButton(onPressed: () => setState(_load), icon: const Icon(Icons.refresh), tooltip: 'Yenile'),
  ]),
  body: FutureBuilder<List<Map<String, dynamic>>>(
   future: _exercises,
   builder: (context, snapshot) {
    if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
    if (snapshot.hasError) return Center(child: TextButton.icon(onPressed: () => setState(_load), icon: const Icon(Icons.refresh), label: const Text('Liste yüklenemedi. Tekrar dene')));
    final all = snapshot.data ?? [];
    final rows = _filtered(all);
    final signedIn = _client.auth.currentUser != null;
    return CustomScrollView(slivers: [
     SliverPadding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), sliver: SliverToBoxAdapter(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
       GymEditorialBanner(title: 'Hareket arşivi', subtitle: '${all.length} hareket', catalogue: true),
       const SizedBox(height: 14),
       TextField(controller: _search, decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: 'Hareket veya kas grubu ara', suffixIcon: _search.text.isEmpty ? null : IconButton(onPressed: _search.clear, icon: const Icon(Icons.close)))),
       const SizedBox(height: 10),
       SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: _categories.map((category) => Padding(
         padding: const EdgeInsets.only(right: 7),
         child: ChoiceChip(label: Text(category), selected: _category == category, onSelected: (_) => setState(() => _category = category)),
       )).toList())),
       if (signedIn) ...[const SizedBox(height: 10), _logsPanel()],
       const SizedBox(height: 14),
       PremiumSectionTitle(_category == 'Tümü' ? 'Tüm hareketler' : _category,
         trailing: Text('${rows.length} hareket', style: Theme.of(context).textTheme.bodySmall)),
     ]))),
     if (rows.isEmpty) const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(24), child: Text('Aramana uygun hareket bulunamadı.', textAlign: TextAlign.center))),
     SliverPadding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), sliver: SliverList.builder(
       itemCount: rows.length,
       itemBuilder: (context, index) {
         final exercise = rows[index];
         final group = exercise['muscle_group']?.toString() ?? '';
         return ExerciseCatalogueTile(
           name: exercise['name']?.toString() ?? 'Hareket', group: group,
           icon: exerciseCategoryIcon(_categoryOf(group)),
           onOpen: () => _showExercise(exercise),
           onAdd: signedIn && !_saving ? () => _addExercise(exercise) : null,
         );
       },
     )),
    ]);
   },
  ),
 );
}

class DailyTipsScreen extends StatelessWidget {
 const DailyTipsScreen({super.key});
 static const tips=[
  ('Isınma','Başlamadan önce rahat tempolu yürüyüş veya hafif eklem hareketleriyle hazırlan.','Hareketleri zorlamadan yap.'),
  ('Teknik','Yeni bir hareketi öğrenirken önce hareketin şeklini kavra.','Eğitmenden gösterim iste.'),
  ('Dinlenme','Antrenman aralarında nefesini toparlamak için kendine zaman tanı.','Dinlenmek antrenmanın parçasıdır.'),
  ('Su','Gün boyunca susadığında su içmeyi hatırla.','Kendini zorlayarak belirli bir miktara ulaşmaya çalışma.'),
  ('Düzen','Sevdiğin hareketleri seçip sürdürülebilir bir rutin oluştur.','Her gün yoğun antrenman yapmak gerekmez.'),
  ('Beslenme','Öğünlerinde çeşitliliği önemse; özel diyet gerekiyorsa uzman desteği al.','Kısıtlayıcı diyetlere yönelme.'),
 ];
 @override Widget build(BuildContext context){final tip=tips[DateTime.now().difference(DateTime(2024,1,1)).inDays%tips.length];return Scaffold(appBar:AppBar(title:const Text('GÜNLÜK ÖNERİLER')),body:ListView(padding:const EdgeInsets.all(20),children:[
  Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(gradient:const LinearGradient(colors:[AppTheme.panelRaised,AppTheme.canvas]),borderRadius:BorderRadius.circular(24)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   const Icon(Icons.lightbulb_outline,color:AppTheme.lime,size:32),const SizedBox(height:12),const Text('BUGÜNÜN ÖNERİSİ',style:TextStyle(color:AppTheme.lime,fontWeight:FontWeight.w900,letterSpacing:1.3,fontSize:11)),const SizedBox(height:8),
   Text(tip.$1,style:const TextStyle(fontSize:24,fontWeight:FontWeight.w900)),const SizedBox(height:8),Text(tip.$2,style:const TextStyle(color:AppTheme.ink,height:1.5)),const SizedBox(height:12),Text(tip.$3,style:const TextStyle(color:AppTheme.muted,fontSize:12)),
  ])),
  const SizedBox(height:22),const Text('HER GÜN HATIRLA',style:TextStyle(color:AppTheme.lime,fontWeight:FontWeight.w900,letterSpacing:1)),
  ...tips.map((t)=>ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.check_circle_outline,color:AppTheme.lime),title:Text(t.$1,style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text(t.$2,style:const TextStyle(color:AppTheme.muted)))),
 ]));}
}
