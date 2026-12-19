import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import 'member_tabs_screen.dart';
import '../staff/staff_application_screen.dart';

class MembershipAccessGate extends StatefulWidget {
  const MembershipAccessGate({super.key});

  @override
  State<MembershipAccessGate> createState() => _MembershipAccessGateState();
}

class _MembershipAccessGateState extends State<MembershipAccessGate> {
  late Future<bool> _access;

  @override
  void initState() {
    super.initState();
    _access = _hasActiveMembership();
  }

  Future<bool> _hasActiveMembership() async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return false;
    final now = DateTime.now().toUtc().toIso8601String();
    final row = await client.from('memberships')
        .select('id')
        .eq('member_id', userId)
        .eq('status', 'active')
        .lte('starts_at', now)
        .gt('ends_at', now)
        .limit(1)
        .maybeSingle();
    return row != null;
  }

  void _retry() {
    setState(() {
      _access = _hasActiveMembership();
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _access,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (snapshot.hasError) {
        return Scaffold(
          body: Center(child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.lock_outline, size: 42),
              const SizedBox(height: 12),
              const Text('Üyelik doğrulanamadı. Güvenlik nedeniyle üye alanı açılmadı.'),
              const SizedBox(height: 12),
              FilledButton(onPressed: _retry, child: const Text('Tekrar dene')),
            ]),
          )),
        );
      }
      if (snapshot.data == true) return const MemberTabsScreen();
      return ExpiredMembershipScreen(onMembershipUpdated: _retry);
    },
  );
}

class ExpiredMembershipScreen extends StatefulWidget {
  const ExpiredMembershipScreen({super.key, required this.onMembershipUpdated});
  final VoidCallback onMembershipUpdated;

  @override
  State<ExpiredMembershipScreen> createState() => _ExpiredMembershipScreenState();
}

class _ExpiredMembershipScreenState extends State<ExpiredMembershipScreen> {
  final _client = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _packages;
  late Future<String?> _phone;

  @override
  void initState() {
    super.initState();
    _packages = _loadPackages();
    _phone = _loadPhone();
  }

  Future<List<Map<String, dynamic>>> _loadPackages() async {
    final rows = await _client.from('membership_packages')
        .select('id,name,duration_days,price')
        .eq('active', true)
        .order('price');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<String?> _loadPhone() async {
    final rows = await _client.from('gym_settings')
        .select('contact_phone')
        .not('contact_phone', 'is', null)
        .limit(1);
    if (rows.isEmpty) return null;
    final phone = rows.first['contact_phone'] as String?;
    return phone?.trim().isEmpty == true ? null : phone?.trim();
  }

  Future<void> _callGym(String? phone) async {
    if (phone == null || phone.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      title: const Text('ÜYELİK BİLGİLERİ'),
      actions: [IconButton(
        tooltip: 'Üyeliği yeniden kontrol et',
        onPressed: widget.onMembershipUpdated,
        icon: const Icon(Icons.refresh),
      )],
    ),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: AppTheme.panel,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppTheme.surfaceBorder),
        ),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.lock_outline, color: AppTheme.lime, size: 32),
          SizedBox(height: 12),
          Text('Üyeliğin şu anda aktif değil.', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          SizedBox(height: 8),
          Text('Üyelik yenilenene kadar uygulamanın üye özellikleri, dersler, rezervasyonlar ve mesajlaşma alanı kapalıdır. Aşağıda yalnızca paket fiyatları ve salon iletişim bilgisi bulunur.', style: TextStyle(color: AppTheme.muted, height: 1.45)),
        ]),
      ),
      const SizedBox(height: 22),
      OutlinedButton.icon(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StaffApplicationScreen())), icon: const Icon(Icons.badge_outlined), label: const Text('Personel başvurusu')),
      TextButton(onPressed: () => _client.auth.signOut(), child: const Text('Çıkış yap')),
      Text('ÜYELİK PAKETLERİ', style: Theme.of(context).textTheme.titleMedium?.copyWith(color: AppTheme.lime, fontWeight: FontWeight.w900)),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _packages,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator());
          if (snapshot.hasError) return const Text('Paket fiyatları şu anda yüklenemiyor.');
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) return const Text('Henüz yayınlanmış üyelik paketi yok. Salonla iletişime geçebilirsin.');
          return Column(children: rows.map((row) => Card(child: ListTile(
            leading: const Icon(Icons.card_membership, color: AppTheme.lime),
            title: Text(row['name']?.toString() ?? 'Üyelik paketi'),
            subtitle: Text('${row['duration_days']} gün'),
            trailing: Text('₺${(row['price'] as num?)?.toStringAsFixed(2) ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w900)),
          ))).toList());
        },
      ),
      const SizedBox(height: 18),
      FutureBuilder<String?>(
        future: _phone,
        builder: (context, snapshot) {
          final phone = snapshot.data;
          return Card(child: ListTile(
            leading: const Icon(Icons.call, color: AppTheme.lime),
            title: const Text('Salon iletişim numarası'),
            subtitle: Text(snapshot.connectionState != ConnectionState.done
              ? 'Yükleniyor…'
              : snapshot.hasError ? 'İletişim bilgisi yüklenemedi.' : phone ?? 'Salon henüz telefon numarası eklemedi.'),
            trailing: phone == null ? null : IconButton(
              tooltip: 'Salonu ara',
              onPressed: () => _callGym(phone),
              icon: const Icon(Icons.phone_forwarded),
            ),
          ));
        },
      ),
      const SizedBox(height: 16),
      OutlinedButton.icon(
        onPressed: widget.onMembershipUpdated,
        icon: const Icon(Icons.refresh),
        label: const Text('Üyeliğimi yeniledim, tekrar kontrol et'),
      ),
    ]),
  );
}
