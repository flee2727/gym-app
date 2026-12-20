import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../auth/auth_providers.dart';
import 'member_dashboard_provider.dart';
import 'member_notifications_screen.dart';

class MemberHomeScreen extends ConsumerWidget {
  const MemberHomeScreen({super.key});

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
