import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/auth_providers.dart';
import 'member_dashboard_provider.dart';
import 'member_notifications_screen.dart';

class MemberHomeScreen extends ConsumerWidget {
  const MemberHomeScreen({super.key});

  Future<void> _showQr(BuildContext context) async {
    try {
      final response = await Supabase.instance.client.functions.invoke(
        'qr-gateway',
        body: {'action': 'create'},
      );
      if (response.status != 200 || response.data is! Map || response.data['token'] == null) {
        throw StateError('QR oluşturulamadı.');
      }
      final token = response.data['token'] as String;
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Giriş QR kodun'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            QrImageView(data: token, size: 220, backgroundColor: Colors.white),
            const SizedBox(height: 12),
            const Text('Bu kod 30 saniye geçerlidir ve yalnızca bir kez kullanılabilir.'),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Kapat'))],
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('QR oluşturulamadı. Aktif üyeliğini ve QR servisini kontrol et.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(memberDashboardProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ana Sayfa'),
        actions: [
          IconButton(
            tooltip: 'Bildirimler',
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MemberNotificationsScreen())),
            icon: const Icon(Icons.notifications_outlined),
          ),
          IconButton(
            tooltip: 'Yenile',
            onPressed: () => ref.invalidate(memberDashboardProvider),
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Çıkış yap',
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: dashboard.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Bilgiler yüklenemedi: $e')),
        data: (data) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(memberDashboardProvider),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text('Merhaba, ${data.name}', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 8),
              const Text('Spor yolculuğunu buradan takip et.'),
              const SizedBox(height: 20),
              _InfoCard(
                icon: Icons.card_membership,
                title: 'Kalan üyelik',
                value: data.remainingDays == null ? 'Aktif üyelik bulunamadı' : '${data.remainingDays} gün',
              ),
              const SizedBox(height: 12),
              _InfoCard(
                icon: Icons.people_alt_outlined,
                title: 'Salon doluluğu',
                value: data.occupancyPercent == null ? 'Henüz ayarlanmadı' : '%${data.occupancyPercent}',
              ),
              const SizedBox(height: 12),
              Card(child: ListTile(
                leading: const Icon(Icons.qr_code_2),
                title: const Text('Giriş QR kodu'),
                subtitle: const Text('30 saniyelik, tek kullanımlık giriş kodu oluştur.'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showQr(context),
              )),

              if (data.error != null) Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(data.error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.title, required this.value});
  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: Icon(icon, color: const Color(0xFF20C5C7), size: 30),
      title: Text(title),
      subtitle: Text(value, style: Theme.of(context).textTheme.titleLarge),
    ),
  );
}
