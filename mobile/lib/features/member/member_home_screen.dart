import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../auth/auth_providers.dart';
import 'member_dashboard_provider.dart';
import 'member_notifications_screen.dart';
import 'member_sport_features_screen.dart';

class MemberHomeScreen extends ConsumerWidget {
  const MemberHomeScreen({super.key});

  Future<void> _showQr(BuildContext context) async {
    try {
      final response = await Supabase.instance.client.functions.invoke('qr-gateway', body: {'action': 'create'});
      if (response.status != 200 || response.data is! Map || response.data['token'] == null) throw StateError('QR oluşturulamadı.');
      final token = response.data['token'] as String;
      if (!context.mounted) return;
      await showDialog<void>(context: context, builder: (context) => AlertDialog(
        title: const Text('Giriş QR kodun'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          QrImageView(data: token, size: 220, backgroundColor: Colors.white),
          const SizedBox(height: 12),
          const Text('Bu kod 30 saniye geçerlidir ve yalnızca bir kez kullanılabilir.'),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Kapat'))],
      ));
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('QR oluşturulamadı. Aktif üyeliğini ve QR servisini kontrol et.')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(memberDashboardProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Row(children: [
          Icon(Icons.bolt, color: AppTheme.lime, size: 25),
          SizedBox(width: 8),
          Text('H2H FITNESS', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
        ]),
        actions: [
          IconButton(tooltip: 'Bildirimler', onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationInboxScreen())), icon: const Icon(Icons.notifications_outlined)),
          IconButton(tooltip: 'Yenile', onPressed: () => ref.invalidate(memberDashboardProvider), icon: const Icon(Icons.refresh)),
          IconButton(tooltip: 'Çıkış yap', onPressed: () => ref.read(authRepositoryProvider).signOut(), icon: const Icon(Icons.logout)),
        ],
      ),
      body: dashboard.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Bilgiler yüklenemedi: $e')),
        data: (data) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(memberDashboardProvider),
          child: ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 28), children: [
            Text('MERHABA', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: AppTheme.lime, letterSpacing: 2, fontWeight: FontWeight.w800)),
            const SizedBox(height: 5),
            Text(data.name, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 5),
            const Text('Bugün kendin için bir adım daha at.', style: TextStyle(color: AppTheme.muted)),
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF263B50), Color(0xFF142236), Color(0xFF101827)]),
                border: Border.all(color: AppTheme.lime.withValues(alpha: .45)),
                boxShadow: [BoxShadow(color: AppTheme.lime.withValues(alpha: .07), blurRadius: 28, offset: const Offset(0, 10))],
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Expanded(child: Text('ÜYELİK DURUMUN', style: TextStyle(color: AppTheme.lime, fontWeight: FontWeight.w800, letterSpacing: 1.4, fontSize: 11))),
                  const Icon(Icons.verified_outlined, color: AppTheme.lime),
                ]),
                const SizedBox(height: 16),
                Text(data.remainingDays == null ? 'Aktif üyelik yok' : '${data.remainingDays}', style: const TextStyle(fontSize: 42, height: 1, fontWeight: FontWeight.w900)),
                const SizedBox(height: 5),
                Text(data.remainingDays == null ? 'Üyelik bilgisi bulunamadı' : 'gün kaldı', style: const TextStyle(color: Colors.white70)),
                const SizedBox(height: 20),
                SizedBox(width: double.infinity, child: FilledButton.icon(
                  onPressed: () => _showQr(context),
                  icon: const Icon(Icons.qr_code_2),
                  label: const Text('SALONA GİRİŞ QR KODU'),
                )),
              ]),
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: _MetricCard(icon: Icons.groups_2_outlined, title: 'Salon doluluğu', value: data.occupancyPercent == null ? '—' : '%${data.occupancyPercent}', hint: 'Anlık durum')),
              const SizedBox(width: 12),
              Expanded(child: _MetricCard(icon: Icons.calendar_month_outlined, title: 'Üyelik', value: data.remainingDays == null ? '—' : '${data.remainingDays} gün', hint: 'Kalan süre')),
            ]),
            if (data.error != null) ...[
              const SizedBox(height: 12),
              Text(data.error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: AppTheme.panel, borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0xFF263650))),
              child: const Row(children: [
                Icon(Icons.local_fire_department_outlined, color: AppTheme.lime, size: 30),
                SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('İstikrar başarı getirir', style: TextStyle(fontWeight: FontWeight.w800)),
                  SizedBox(height: 3),
                  Text('Antrenmanını ve gelişimini takip etmeyi unutma.', style: TextStyle(color: AppTheme.muted, fontSize: 12)),
                ])),
                Icon(Icons.chevron_right, color: AppTheme.muted),
              ]),
            ),
            const SizedBox(height: 18),
            const Text('SANA ÖZEL', style: TextStyle(color: AppTheme.lime, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
            const SizedBox(height: 10),
            _HomeActionCard(
              icon: Icons.auto_awesome,
              title: 'AI spor asistanın',
              subtitle: 'Antrenman ve alışkanlıkların hakkında sorularını yanıtla.',
              label: 'Asistanı aç',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SportsAssistantScreen())),
            ),
            const SizedBox(height: 10),
            _HomeActionCard(
              icon: Icons.insights_outlined,
              title: 'Günlük aktiviten',
              subtitle: 'Bugünkü antrenman, öğün ve su kayıtlarını görüntüle.',
              label: 'Aktiviteyi görüntüle',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DailyActivityScreen())),
            ),
            const SizedBox(height: 10),
            _HomeActionCard(
              icon: Icons.emoji_events_outlined,
              title: 'Hedeflerin ve başarıların',
              subtitle: 'Kazandığın rozetleri ve gelişim kayıtlarını keşfet.',
              label: 'Gelişim merkezine git',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MemberGrowthHubScreen())),
            ),
          ]),
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.icon, required this.title, required this.value, required this.hint});
  final IconData icon;
  final String title, value, hint;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: AppTheme.panel, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF263650))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: AppTheme.lime, size: 23),
      const SizedBox(height: 14),
      Text(value, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900)),
      const SizedBox(height: 3),
      Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
      Text(hint, style: const TextStyle(color: AppTheme.muted, fontSize: 10)),
    ]),
  );
}

class _HomeActionCard extends StatelessWidget {
  const _HomeActionCard({required this.icon, required this.title, required this.subtitle, required this.label, required this.onTap});
  final IconData icon;
  final String title, subtitle, label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Container(width: 48, height: 48,
            decoration: BoxDecoration(color: AppTheme.accentSoft, borderRadius: BorderRadius.circular(15)),
            child: Icon(icon, color: AppTheme.lime, size: 25)),
          const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(color: AppTheme.muted, fontSize: 12, height: 1.3)),
            const SizedBox(height: 8),
            Text(label.toUpperCase(), style: const TextStyle(color: AppTheme.lime, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: .6)),
          ])),
          const Icon(Icons.arrow_forward_ios, size: 15, color: AppTheme.muted),
        ]),
      ),
    ),
  );
}
