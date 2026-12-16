import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../member/member_home_screen.dart';

import 'onboarding_repository.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _signature = TextEditingController();
  final Map<String, bool> _health = {
    'heart_condition': false,
    'blood_pressure': false,
    'diabetes': false,
    'asthma': false,
    'joint_back_issue': false,
    'regular_medication': false,
  };
  bool _kvkk = false, _healthConsent = false, _busy = false;
  String? _error;

  @override
  void dispose() { _signature.dispose(); super.dispose(); }

  Future<void> _save() async {
    if (!_kvkk || !_healthConsent || _signature.text.trim().length < 3) {
      setState(() => _error = 'Devam etmek için iki onayı işaretle ve adını imza alanına yaz.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      await OnboardingRepository(Supabase.instance.client).saveOnboarding(
        healthAnswers: _health,
        healthConsent: _healthConsent,
        kvkkConsent: _kvkk,
        signedName: _signature.text,
      );
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const MemberHomeScreen()),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Kayıt tamamlanamadı. Bağlantını ve veritabanı migration durumunu kontrol et.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Üyelik başlangıcı')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Text('Sağlık bilgileri', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 8),
      const Text('Aşağıdaki sorular yalnızca antrenman güvenliği için ön bilgi toplar. Tanı veya tedavi amacı taşımaz.'),
      const SizedBox(height: 12),
      ..._health.keys.map((key) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text({
          'heart_condition': 'Kalp rahatsızlığım var',
          'blood_pressure': 'Tansiyon problemim var',
          'diabetes': 'Diyabetim var',
          'asthma': 'Astımım var',
          'joint_back_issue': 'Eklem veya bel/sırt problemim var',
          'regular_medication': 'Düzenli ilaç kullanıyorum',
        }[key]!),
        value: _health[key]!,
        onChanged: (value) => setState(() => _health[key] = value),
      )),
      const Divider(height: 32),
      Text('Açık rızalar', style: Theme.of(context).textTheme.headlineSmall),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        value: _kvkk,
        onChanged: (v) => setState(() => _kvkk = v ?? false),
        title: const Text('KVKK aydınlatma metnini okudum ve kabul ediyorum.'),
        subtitle: const Text('Bu onay, aydınlatma metni sunumunun kaydıdır; hukuki değerlendirme yerine geçmez.'),
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        value: _healthConsent,
        onChanged: (v) => setState(() => _healthConsent = v ?? false),
        title: const Text('Sağlık verilerimin belirtilen amaçla işlenmesine açık rıza veriyorum.'),
      ),
      const Divider(height: 32),
      Text('Dijital sözleşme', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 8),
      const Text('Bu ekran geliştirme taslağıdır. Gerçek sözleşme metni, sürümü ve hukuki geçerlilik değerlendirmesi işletme tarafından onaylanmalıdır.'),
      const SizedBox(height: 12),
      TextField(controller: _signature, decoration: const InputDecoration(
        labelText: 'Ad soyad (dijital imza taslağı)', border: OutlineInputBorder())),
      if (_error != null) ...[
        const SizedBox(height: 12),
        Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ],
      const SizedBox(height: 20),
      FilledButton(
        onPressed: _busy ? null : _save,
        child: _busy ? const CircularProgressIndicator() : const Text('Bilgileri kaydet'),
      ),
    ]),
  );
}
