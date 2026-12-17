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
  final _client = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _packages;
  late Future<Map<String, dynamic>?> _gym;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _packages = _client.from('membership_packages')
        .select('id,name,duration_days,price')
        .eq('active', true)
        .order('price')
        .then((rows) => List<Map<String, dynamic>>.from(rows));
    _gym = _client.from('gym_settings')
        .select('gym_name,contact_phone')
        .limit(1)
        .maybeSingle();
  }

  String _money(dynamic value) {
    final amount = value is num ? value : num.tryParse(value?.toString() ?? '');
    if (amount == null) return 'Fiyat bilgisi alınamadı';
    return '₺${amount.toStringAsFixed(2)}';
  }

  Future<void> _callGym(String? phone) async {
    if (phone == null || phone.trim().isEmpty) {
      _message('Salon henüz iletişim telefonu eklememiş.');
      return;
    }
    final uri = Uri(scheme: 'tel', path: phone.trim());
    try {
      await launchUrl(uri);
    } catch (_) {
      _message('Telefon araması başlatılamadı.');
    }
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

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
      onRefresh: () async => setState(_load),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 32),
        children: [
          FutureBuilder<Map<String, dynamic>?>(
            future: _gym,
            builder: (context, snapshot) {
              final name = snapshot.data?['gym_name']?.toString() ?? 'H2HFITNESS';
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name.toUpperCase(), style: const TextStyle(
                    color: AppTheme.muted, fontSize: 11,
                    fontWeight: FontWeight.w800, letterSpacing: 1.5,
                  )),
                  const SizedBox(height: 8),
                  Text('Sana uygun üyeliği seç.',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w900, letterSpacing: -.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Salon sahibinin yayınladığı güncel paketleri ve ücretleri burada görebilirsin. Paket veya fiyat değişiklikleri otomatik olarak bu ekrana yansır.',
                    style: TextStyle(color: AppTheme.muted, height: 1.5),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 22),
          const Text('YAYINDAKİ PAKETLER', style: TextStyle(
            color: AppTheme.muted, fontSize: 11,
            fontWeight: FontWeight.w900, letterSpacing: 1.4,
          )),
          const SizedBox(height: 10),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _packages,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(28),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return _notice(Icons.cloud_off_outlined,
                  'Paketler şu anda yüklenemiyor.',
                  'Bağlantını kontrol edip yeniden deneyebilirsin.');
              }
              final rows = snapshot.data ?? [];
              if (rows.isEmpty) {
                return _notice(Icons.inventory_2_outlined,
                  'Henüz yayınlanmış paket yok.',
                  'Yeni paketler eklendiğinde burada görüntülenecek.');
              }
              return Column(
                children: rows.map((row) {
                  final days = row['duration_days'] as num? ?? 0;
                  return Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppTheme.panel,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppTheme.surfaceBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Icon(Icons.fitness_center, color: AppTheme.white),
                          const SizedBox(width: 9),
                          Expanded(child: Text(
                            row['name']?.toString() ?? 'Üyelik paketi',
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                          )),
                          const Icon(Icons.verified_outlined, color: AppTheme.muted),
                        ]),
                        const SizedBox(height: 18),
                        Text(_money(row['price']), style: const TextStyle(
                          fontSize: 30, fontWeight: FontWeight.w900,
                          letterSpacing: -.8, color: AppTheme.white,
                        )),
                        const SizedBox(height: 4),
                        Text('${days.toStringAsFixed(0)} günlük üyelik',
                          style: const TextStyle(color: AppTheme.muted)),
                      ],
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 12),
          FutureBuilder<Map<String, dynamic>?>(
            future: _gym,
            builder: (context, snapshot) {
              final phone = snapshot.data?['contact_phone']?.toString();
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.panel,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.surfaceBorder),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('PAKET HAKKINDA BİLGİ AL',
                    style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: .5)),
                  const SizedBox(height: 6),
                  const Text('Satın alma, ödeme ve paket ayrıntıları için salonla iletişime geçebilirsin.',
                    style: TextStyle(color: AppTheme.muted, height: 1.4)),
                  const SizedBox(height: 12),
                  SizedBox(width: double.infinity, child: OutlinedButton.icon(
                    onPressed: snapshot.connectionState == ConnectionState.done
                      ? () => _callGym(phone) : null,
                    icon: const Icon(Icons.call_outlined),
                    label: const Text('Salonu ara'),
                  )),
                ]),
              );
            },
          ),
        ],
      ),
    ),
  );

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
        style: const TextStyle(color: AppTheme.muted)),
    ]),
  );
}
