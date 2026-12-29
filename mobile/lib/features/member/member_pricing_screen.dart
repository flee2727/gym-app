import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';

class MemberPricingScreen extends StatefulWidget {
  const MemberPricingScreen({super.key});

  @override
  State<MemberPricingScreen> createState() => _MemberPricingScreenState();
}

class _MemberPricingScreenState extends State<MemberPricingScreen> {
  late Future<Map<String, dynamic>> _catalogue;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _catalogue = Supabase.instance.client
        .rpc('get_public_membership_catalogue')
        .then((value) => Map<String, dynamic>.from(value as Map));
  }

  Future<void> _refresh() async {
    setState(_load);
    await _catalogue;
  }

  String _money(dynamic value) {
    final amount = value is num ? value : num.tryParse(value?.toString() ?? '');
    if (amount == null) return 'Fiyat bilgisi yok';
    return '₺${amount.toStringAsFixed(2)}';
  }

  Future<void> _callGym(String? phone) async {
    if (phone == null || phone.trim().isEmpty) {
      _message('Salon henüz iletişim telefonu eklememiş.');
      return;
    }
    try {
      await launchUrl(Uri(scheme: 'tel', path: phone.trim()));
    } catch (_) {
      _message('Telefon araması başlatılamadı.');
    }
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Widget _notice(IconData icon, String title, String detail) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: AppTheme.panel,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppTheme.surfaceBorder),
    ),
    child: Column(children: [
      Icon(icon, size: 30, color: AppTheme.muted),
      const SizedBox(height: 10),
      Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      const SizedBox(height: 5),
      Text(detail, textAlign: TextAlign.center,
        style: const TextStyle(color: AppTheme.muted, height: 1.4)),
    ]),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('ÜYELİK PAKETLERİ'),
      actions: [
        IconButton(
          tooltip: 'Yenile',
          onPressed: () => setState(_load),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _refresh,
      child: FutureBuilder<Map<String, dynamic>>(
        future: _catalogue,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: [
                _notice(Icons.cloud_off_outlined,
                  'Fiyatlar şu anda yüklenemiyor.',
                  'Bağlantıyı kontrol edip yeniden deneyebilirsin.'),
              ],
            );
          }
          final data = snapshot.data ?? {};
          final gymName = data['gym_name']?.toString() ?? 'H2HFITNESS';
          final phone = data['contact_phone']?.toString();
          final packages = List<Map<String, dynamic>>.from(
            (data['packages'] as List? ?? []).map((row) => Map<String, dynamic>.from(row as Map)),
          );

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 32),
            children: [
              Container(
                padding: const EdgeInsets.all(21),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppTheme.accentSoft, AppTheme.panel],
                  ),
                  borderRadius: BorderRadius.circular(23),
                  border: Border.all(color: AppTheme.lime.withValues(alpha: .22)),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('H2H FITNESS • ÜYELİK',
                    style: TextStyle(color: AppTheme.lime, fontSize: 10,
                      fontWeight: FontWeight.w900, letterSpacing: 1.4)),
                  const SizedBox(height: 9),
                  Text(gymName,
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 7),
                  const Text('Üyelik paketlerini ve güncel fiyatları giriş yapmadan inceleyebilirsin.',
                    style: TextStyle(color: AppTheme.muted, height: 1.45)),
                ]),
              ),
              const SizedBox(height: 24),
              const Text('YAYINDAKİ PAKETLER',
                style: TextStyle(color: AppTheme.muted, fontSize: 11,
                  fontWeight: FontWeight.w900, letterSpacing: 1.4)),
              const SizedBox(height: 11),
              if (packages.isEmpty)
                _notice(Icons.inventory_2_outlined, 'Henüz paket yayınlanmamış.',
                  'Salon yeni paket eklediğinde burada görüntülenecek.')
              else
                ...packages.map((row) {
                  final days = row['duration_days'] as num? ?? 0;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(19),
                    decoration: BoxDecoration(
                      color: AppTheme.panel,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppTheme.surfaceBorder),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        const Icon(Icons.fitness_center, color: AppTheme.lime),
                        const SizedBox(width: 10),
                        Expanded(child: Text(row['name']?.toString() ?? 'Üyelik paketi',
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
                        const Icon(Icons.verified_outlined, color: AppTheme.muted),
                      ]),
                      const SizedBox(height: 17),
                      Text(_money(row['price']),
                        style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 4),
                      Text('${days.toStringAsFixed(0)} günlük üyelik',
                        style: const TextStyle(color: AppTheme.muted)),
                    ]),
                  );
                }),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(17),
                decoration: BoxDecoration(
                  color: AppTheme.panel,
                  borderRadius: BorderRadius.circular(19),
                  border: Border.all(color: AppTheme.surfaceBorder),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('PAKET HAKKINDA BİLGİ AL',
                    style: TextStyle(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  const Text('Bu ekrandan ödeme alınmaz veya otomatik yenileme başlatılmaz. Satın alma, toplam ücret, yenileme ve iptal koşulları için salonla iletişime geçebilirsin.',
                    style: TextStyle(color: AppTheme.muted, height: 1.4)),
                  const SizedBox(height: 12),
                  SizedBox(width: double.infinity, child: OutlinedButton.icon(
                    onPressed: () => _callGym(phone),
                    icon: const Icon(Icons.call_outlined),
                    label: const Text('Salonu ara'),
                  )),
                ]),
              ),
            ],
          );
        },
      ),
    ),
  );
}
