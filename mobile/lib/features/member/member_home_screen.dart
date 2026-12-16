import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import 'member_dashboard_provider.dart';

class MemberHomeScreen extends ConsumerWidget {
  const MemberHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(memberDashboardProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ana Sayfa'),
        actions: [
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
              const Card(child: ListTile(
                leading: Icon(Icons.qr_code_2),
                title: Text('Giriş QR kodu'),
                subtitle: Text('Tek kullanımlık güvenli QR sistemi sonraki adımda bağlanacak.'),
              )),
              const Card(child: ListTile(
                leading: Icon(Icons.fitness_center),
                title: Text('Antrenman programım'),
                subtitle: Text('Antrenman modülü hazırlanıyor.'),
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
