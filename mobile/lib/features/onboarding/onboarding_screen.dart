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
  final _otherHealth = TextEditingController();
  final Map<String, bool> _conditions = {
    'heart_condition': false,
    'blood_pressure': false,
    'diabetes': false,
    'asthma': false,
    'joint_back_issue': false,
    'regular_medication': false,
    'other_condition': false,
    'none': false,
    'prefer_not_to_say': false,
  };
  bool _kvkk = false, _healthConsent = false, _busy = false;
  String _sportHistory = 'never';
  String? _error;

  @override
  void dispose() { _signature.dispose(); _otherHealth.dispose(); super.dispose(); }

  String _sportLabel(String value) => const {
    'never': 'Daha önce düzenli spor yapmadım',
    'under_1_month': '1 aydan az',
    '1_3_months': '1–3 ay',
    '3_6_months': '3–6 ay',
    '6_12_months': '6–12 ay',
    'over_1_year': '1 yıldan fazla',
  }[value]!;

  Future<void> _save() async {
    if (!_kvkk || _signature.text.trim().length < 3) {
      setState(() => _error = 'KVKK bilgilendirmesini onayla ve adını imza alanına yaz.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      final answers = <String, dynamic>{'sport_history': _sportHistory};
      if (_healthConsent) {
        for (final entry in _conditions.entries) {
          answers[entry.key] = entry.value;
        }
        if (_conditions['other_condition'] == true) {
          answers['other_condition_note'] = _otherHealth.text.trim();
        }
      }
      await OnboardingRepository(Supabase.instance.client).saveOnboarding(
        healthAnswers: answers,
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
      if (mounted) setState(() => _error = 'Kayıt tamamlanamadı. Bağlantını ve veritabanı kurulumunu kontrol et.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Spor geçmişim ve sağlık bilgilerim')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Seni tanıyalım', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      const Text('Bu kısa form, antrenman deneyimini ve paylaşırsan kendi beyan ettiğin sağlık bilgilerini antrenör ekibine iletmek içindir. Tanı koymaz veya tedavi önermez.'),
      const SizedBox(height: 22),
      Text('1. Daha önce ne kadar süre spor yaptın?', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      ...['never','under_1_month','1_3_months','3_6_months','6_12_months','over_1_year'].map((value) => RadioListTile<String>(
        contentPadding: EdgeInsets.zero,
        value: value,
        groupValue: _sportHistory,
        title: Text(_sportLabel(value)),
        onChanged: (v) => setState(() => _sportHistory = v!),
      )),
      const Divider(height: 30),
      Text('2. Paylaşmak istediğin sağlık bilgileri', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 6),
      const Text('Sağlık bilgileri hassastır. Bu bölümü doldurmak zorunda değilsin. Açık rıza vermeden sağlık seçimin veya açıklaman kaydedilmez.'),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        value: _healthConsent,
        onChanged: (v) => setState(() => _healthConsent = v ?? false),
        title: const Text('Sağlık bilgilerimin spor güvenliği amacıyla işlenmesine açık rıza veriyorum.'),
      ),
      if (_healthConsent) ...[
        const SizedBox(height: 8),
        const Text('Aşağıdakilerden sana uyanları seçebilirsin. Birden fazla seçim yapabilirsin.'),
        ..._conditions.keys.where((key) => key != 'none' && key != 'prefer_not_to_say').map((key) => CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _conditions[key],
          title: Text({
            'heart_condition':'Kalp veya dolaşım sistemiyle ilgili bir durum',
            'blood_pressure':'Tansiyonla ilgili bir durum',
            'diabetes':'Diyabet',
            'asthma':'Astım veya solunumla ilgili bir durum',
            'joint_back_issue':'Eklem, bel veya sırt problemi',
            'regular_medication':'Düzenli ilaç kullanımı',
            'other_condition':'Başka bir sağlık durumu',
          }[key]!),
          onChanged: (v) => setState(() => _conditions[key] = v ?? false),
        )),
        if (_conditions['other_condition'] == true)
          TextField(controller: _otherHealth, maxLines: 2, decoration: const InputDecoration(labelText: 'İstersen kısaca açıkla')),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _conditions['none'],
          title: const Text('Belirttiğim bir sağlık durumum yok'),
          onChanged: (v) => setState(() {
            _conditions['none'] = v ?? false;
            if (v == true) {
              for (final key in _conditions.keys.where((k) => k != 'none' && k != 'prefer_not_to_say')) { _conditions[key] = false; }
              _otherHealth.clear();
            }
          }),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _conditions['prefer_not_to_say'],
          title: const Text('Sağlık durumumu belirtmek istemiyorum'),
          onChanged: (v) => setState(() {
            _conditions['prefer_not_to_say'] = v ?? false;
            if (v == true) {
              for (final key in _conditions.keys.where((k) => k != 'prefer_not_to_say')) { _conditions[key] = false; }
              _otherHealth.clear();
            }
          }),
        ),
      ],
      const Divider(height: 30),
      Text('3. Onay ve gönderim', style: Theme.of(context).textTheme.titleLarge),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        value: _kvkk,
        onChanged: (v) => setState(() => _kvkk = v ?? false),
        title: const Text('KVKK bilgilendirme metnini okudum.'),
        subtitle: const Text('İşletme, uygulamada gerçek kullanımdan önce hukuken onaylanmış aydınlatma metnini sunmalıdır.'),
      ),
      const SizedBox(height: 8),
      TextField(controller: _signature, decoration: const InputDecoration(labelText: 'Ad soyad', border: OutlineInputBorder())),
      if (_error != null) ...[
        const SizedBox(height: 12),
        Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ],
      const SizedBox(height: 20),
      FilledButton.icon(
        onPressed: _busy ? null : _save,
        icon: const Icon(Icons.check_circle_outline),
        label: _busy ? const CircularProgressIndicator() : const Text('Onayla ve Gönder'),
      ),
    ]),
  );
}
