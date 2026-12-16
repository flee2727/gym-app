import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../auth/auth_providers.dart';

class MemberHomeScreen extends ConsumerWidget {
  const MemberHomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Ana Sayfa'),
      actions: [IconButton(tooltip: 'Çıkış yap', onPressed: () => ref.read(authRepositoryProvider).signOut(), icon: const Icon(Icons.logout))]),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Text('Hoş geldin!', style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 8),
      const Text('Üyelik ve antrenman bilgilerin burada görüntülenecek.'),
      const SizedBox(height: 24),
      const Card(child: ListTile(leading: Icon(Icons.qr_code_2), title: Text('Giriş QR kodu'),
        subtitle: Text('Güvenli QR servisi bağlandığında etkinleşecek.'))),
      const Card(child: ListTile(leading: Icon(Icons.fitness_center), title: Text('Antrenman programım'),
        subtitle: Text('Henüz atanmış program bulunmuyor.'))),
    ]),
  );
}
