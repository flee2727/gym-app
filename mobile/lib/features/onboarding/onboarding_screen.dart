import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../member/member_tabs_screen.dart';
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
  bool _kvkk = false, _contractAccepted = false, _healthConsent = false, _busy = false, _kvkkLoading = true;
  String _sportHistory = 'never';
  String? _kvkkNotice;
  String? _kvkkVersion;
  String? _kvkkLoadError;
  String? _contractText;
  String? _contractVersion;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadKvkkNotice();
  }

  Future<void> _loadKvkkNotice() async {
    try {
      final rows = await Supabase.instance.client.from('gym_settings')
          .select('kvkk_notice,kvkk_notice_version,membership_contract_text,membership_contract_version').order('created_at').limit(1);
      if (rows.isNotEmpty) {
        final row = rows.first;
        _kvkkNotice = row['kvkk_notice'] as String?;
        _kvkkVersion = row['kvkk_notice_version'] as String?;
        _contractText = row['membership_contract_text'] as String?;
        _contractVersion = row['membership_contract_version'] as String?;
      }
    } catch (_) {
      _kvkkLoadError = 'Aydınlatma metni yüklenemedi. Veritabanı kurulumunu kontrol edin.';
    } finally {
      if (mounted) setState(() => _kvkkLoading = false);
    }
  }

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
    if (_kvkkLoading || _kvkkNotice == null || _kvkkNotice!.trim().length < 100 || _kvkkVersion == null || _contractText == null || _contractText!.trim().length < 200 || _contractVersion == null) {
      setState(() => _error = 'İşletme henüz geçerli KVKK aydınlatma metnini tanımlamadı. Kayıt tamamlanamaz.');
      return;
    }
    if (!_kvkk || !_contractAccepted || _signature.text.trim().length < 3) {
      setState(() => _error = 'KVKK metnini ve üyelik sözleşmesini onayla; adını imza alanına yaz.');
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
        kvkkVersion: _kvkkVersion!,
        contractVersion: _contractVersion!,
        signedName: _signature.text,
      );
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const MemberTabsScreen()),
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
      const Text('Bu form, antrenman deneyimini ve kendi beyanınla paylaştığın sağlık bilgilerini öğrenerek antrenmanını daha güvenli planlamaya yardımcı olmak içindir. Bildirdiğin sakatlıklar, eklem veya bel-sırt sorunları, ameliyat geçmişi, tansiyon, kalp-dolaşım veya solunumla ilgili durumlar, düzenli ilaç kullanımı ve doktorunun egzersiz kısıtlamaları; antrenörün tarafından hareket seçimi, hareket açıklığı ve antrenman yoğunluğu değerlendirilirken dikkate alınabilir. Amacımız mevcut durumunu zorlayabilecek hareketlerden kaçınmaya ve gereksiz sakatlanma riskini azaltmaya yardımcı olmaktır. Bu form tıbbi değerlendirme, teşhis veya tedavi yerine geçmez. Ağrı, baş dönmesi, nefes darlığı veya olağan dışı bir belirti hissedersen egzersizi durdurup antrenörüne bildir; gerektiğinde sağlık uzmanına danış.'),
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
      const Text('Yalnızca antrenman güvenliği açısından önemli olduğunu düşündüğün bilgileri paylaş. Örneğin mevcut sakatlıklarını, hareket kısıtlılıklarını, daha önce geçirdiğin ve egzersizi etkileyebilecek ameliyatları veya doktorunun yapmamanı söylediği hareketleri belirtebilirsin. Bu bilgiler uygun olmayan hareketleri seçmemeye ve programını durumuna göre uyarlamaya yardımcı olur. Gereksiz tıbbi belge veya ayrıntı istenmez. Bu alanı doldurmak zorunda değilsin; açık rıza vermeden sağlık yanıtların kaydedilmez.'),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const Text('Sağlık verileri açık rıza metnini oku'),
        children: const [Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: Text('Açık rıza metni: Kalp-dolaşım, tansiyon, solunum, diyabet, sakatlık, eklem-bel-sırt sorunları, ameliyat, düzenli ilaç kullanımı ve doktor kısıtlamaları gibi tarafımdan gönüllü olarak paylaşılan sağlık bilgilerimin; antrenman güvenliğimin değerlendirilmesi, uygun olmayan hareketlerden kaçınılması ve egzersiz programımın mevcut kısıtlamalarıma göre uyarlanması amacıyla HeadtoHead Fitness tarafından işlenmesine açık rıza veriyorum. Bu bilgiler teşhis veya tedavi amacıyla kullanılmaz. Sağlık bilgisi paylaşmak zorunlu değildir; açık rıza vermemem üyelik hizmetinin diğer unsurlarından yararlanmamı engellemez, ancak güvenli program uyarlaması için gerekli bilgiler bulunmayabilir. Açık rızamı geleceğe etkili olarak geri alabileceğimi ve geri alma talebimi h2hfitness.destek@gmail.com adresine iletebileceğimi biliyorum. Geri alma öncesindeki işlemenin hukuka uygunluğu etkilenmez.' ),
        )],
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        value: _healthConsent,
        onChanged: (v) => setState(() => _healthConsent = v ?? false),
        title: const Text('Yukarıdaki sağlık verileri açık rıza metnini okudum ve kabul ediyorum.'),
        subtitle: const Text('Bu seçim isteğe bağlıdır. Sağlık bilgilerini paylaşmazsan bu alanlar kaydedilmez.'),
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
      if (_contractText == null || _contractText!.trim().length < 200)
        const ListTile(
          leading: Icon(Icons.warning_amber),
          title: Text('Üyelik sözleşmesi henüz tanımlanmadı'),
          subtitle: Text('Salon sahibi, Salon Ayarları bölümünden işletmeye özel ve hukukçu tarafından incelenmiş sözleşmeyi eklemelidir.'),
        )
      else ...[
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text('Üyelik sözleşmesini oku (' + (_contractVersion ?? 'sürüm') + ')'),
          children: [Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SelectableText(_contractText!),
          )],
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _contractAccepted,
          onChanged: (v) => setState(() => _contractAccepted = v ?? false),
          title: const Text('Üyelik sözleşmesini okudum ve kabul ediyorum.'),
          subtitle: const Text('Kabul ettiğin sözleşme sürümü kayıt altına alınır.'),
        ),
      ],
      if (_kvkkLoading)
        const ListTile(leading: CircularProgressIndicator(), title: Text('KVKK aydınlatma metni yükleniyor…'))
      else if (_kvkkLoadError != null)
        ListTile(leading: const Icon(Icons.error_outline), title: Text(_kvkkLoadError!))
      else if (_kvkkNotice == null || _kvkkNotice!.trim().length < 100)
        const ListTile(
          leading: Icon(Icons.warning_amber),
          title: Text('Kayıt şu anda tamamlanamıyor'),
          subtitle: Text('Salon sahibi, Salon Ayarları bölümünden işletmeye özel ve hukukçu tarafından incelenmiş KVKK aydınlatma metnini eklemelidir.'),
        )
      else ...[
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text('KVKK aydınlatma metnini oku (' + (_kvkkVersion ?? 'sürüm') + ')'),
          children: [Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SelectableText(_kvkkNotice!),
          )],
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _kvkk,
          onChanged: (v) => setState(() => _kvkk = v ?? false),
          title: const Text('KVKK aydınlatma metnini okudum.'),
          subtitle: const Text('Bu onay, aydınlatma metninin tarafına sunulduğunu belirtir; sağlık verilerinin işlenmesine açık rıza yerine geçmez.'),
        ),
      ],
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
