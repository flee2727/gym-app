import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';

import 'onboarding_repository.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, required this.onCompleted});
  final VoidCallback onCompleted;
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
  bool _kvkk = false, _contractAccepted = false, _healthConsent = false, _busy = false, _kvkkLoading = true, _ageLoading = true;
  String _sportHistory = 'never';
  String? _kvkkNotice;
  String? _kvkkVersion;
  String? _kvkkLoadError;
  String? _contractText;
  String? _contractVersion;
  String? _ageStatus;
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
      try {
        final status = await Supabase.instance.client.rpc('my_age_review_status');
        _ageStatus = status is String ? status : 'pending';
      } catch (_) {
        _ageStatus = 'pending';
      }
    } catch (_) {
      _kvkkLoadError = 'Aydınlatma metni yüklenemedi. Veritabanı kurulumunu kontrol edin.';
      _ageStatus = 'pending';
    } finally {
      if (mounted) setState(() { _kvkkLoading = false; _ageLoading = false; });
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
    if (_healthConsent && _ageStatus != 'adult_review_recorded') {
      setState(() => _error = 'Sağlık verisi paylaşımı için yaş doğrulaması gerekiyor. Sağlık rızası olmadan kayıt olabilirsin.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    var completed = false;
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
      completed = true;
    } catch (_) {
      if (mounted) setState(() => _error = 'Kayıt tamamlanamadı. Bağlantını ve veritabanı kurulumunu kontrol et.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (completed && mounted) widget.onCompleted();
  }

  Widget _healthOption(String key, String title, String subtitle, IconData icon) {
    final selected = _conditions[key] ?? false;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        color: selected ? AppTheme.lime.withValues(alpha: .09) : AppTheme.panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: selected ? AppTheme.lime.withValues(alpha: .65) : AppTheme.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => setState(() {
          final next = !selected;
          if (key == 'none' && next) {
            for (final k in _conditions.keys) { _conditions[k] = false; }
          } else if (key == 'prefer_not_to_say' && next) {
            for (final k in _conditions.keys) { _conditions[k] = false; }
          } else if (next) {
            _conditions['none'] = false;
            _conditions['prefer_not_to_say'] = false;
          }
          _conditions[key] = next;
          if (key == 'other_condition' && !next) _otherHealth.clear();
        }),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(children: [
            Container(
              width: 42, height: 42,
              decoration: BoxDecoration(
                color: selected ? AppTheme.lime.withValues(alpha: .16) : AppTheme.panelRaised,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: selected ? AppTheme.lime : AppTheme.muted, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(subtitle, style: const TextStyle(color: AppTheme.muted, fontSize: 12, height: 1.3)),
            ])),
            const SizedBox(width: 8),
            Icon(selected ? Icons.check_circle : Icons.circle_outlined,
              color: selected ? AppTheme.lime : AppTheme.muted),
          ]),
        ),
      ),
    );
  }

  Widget _sectionTitle(String step, String title, String subtitle) => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: 36, height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppTheme.lime.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.lime.withValues(alpha: .22)),
        ),
        child: Text(
          step,
          style: const TextStyle(
            color: AppTheme.lime,
            fontWeight: FontWeight.w900,
            fontFamily: AppTheme.displayFont,
            fontSize: 12,
          ),
        ),
      ),
      const SizedBox(width: 11),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          title,
          style: const TextStyle(
            fontFamily: AppTheme.displayFont,
            fontSize: 19,
            fontWeight: FontWeight.w600,
            letterSpacing: -.3,
          ),
        ),
        const SizedBox(height: 3),
        Text(subtitle, style: const TextStyle(color: AppTheme.muted, fontSize: 11.5, height: 1.45)),
      ])),
    ]),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      titleSpacing: 18,
      title: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.badge_outlined, color: AppTheme.lime, size: 21),
          SizedBox(width: 9),
          Text('PROFİLİNİ TAMAMLA'),
        ],
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Color(0xFF1D2D26), Color(0xFF121B29), Color(0xFF0F1723)],
            ),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: AppTheme.lime.withValues(alpha: .30)),
            boxShadow: [
              BoxShadow(color: AppTheme.lime.withValues(alpha: .05), blurRadius: 30, offset: const Offset(0, 12)),
            ],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.health_and_safety_outlined, color: AppTheme.lime, size: 25),
              const SizedBox(width: 9),
              Text('H2H FITNESS  /  ÜYE PROFİLİ', style: TextStyle(color: AppTheme.lime.withValues(alpha: .95), fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.1)),
            ]),
            const SizedBox(height: 15),
            const Text(
              'Seni daha iyi\ntanıyalım.',
              style: TextStyle(
                fontFamily: AppTheme.displayFont,
                fontSize: 31,
                height: .94,
                fontWeight: FontWeight.w700,
                letterSpacing: -1.2,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Birkaç kısa adımla antrenman deneyimini ve ihtiyaçlarını öğrenelim. Paylaştığın bilgiler, sana uygun bir deneyim sunulmasına yardımcı olur.',
              style: TextStyle(color: Colors.white70, height: 1.5, fontSize: 13),
            ),
            const SizedBox(height: 17),
            Row(children: [
              _progressPill('01', 'Spor geçmişi', true),
              const SizedBox(width: 7),
              _progressPill('02', 'Sağlık bilgisi', true),
              const SizedBox(width: 7),
              _progressPill('03', 'Onaylar', true),
            ]),
          ]),
        ),
        const SizedBox(height: 22),
        _sectionTitle('01', 'Spor geçmişin', 'Daha önce ne kadar süre düzenli spor yaptın?'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              ...['never','under_1_month','1_3_months','3_6_months','6_12_months','over_1_year'].map((value) {
                final selected = _sportHistory == value;
                return ChoiceChip(
                  label: Text(_sportLabel(value)),
                  selected: selected,
                  onSelected: (_) => setState(() => _sportHistory = value),
                  selectedColor: AppTheme.lime.withValues(alpha: .18),
                  labelStyle: TextStyle(color: selected ? AppTheme.lime : Colors.white, fontWeight: selected ? FontWeight.w800 : FontWeight.w500),
                  side: BorderSide(color: selected ? AppTheme.lime.withValues(alpha: .7) : const Color(0xFF30415C)),
                  showCheckmark: false,
                );
              }),
            ]),
          ),
        ),
        const SizedBox(height: 23),
        _sectionTitle('02', 'Sağlık ve egzersiz güvenliği', 'Yalnızca paylaşmak istediğin ve antrenmanını etkileyebilecek bilgileri seç.'),
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: const Color(0xFF17283A),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFF31506A)),
          ),
          child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.info_outline, color: AppTheme.lime, size: 21),
            SizedBox(width: 10),
            Expanded(child: Text(
              'Bu bölüm teşhis veya tedavi amacı taşımaz. Bilgiler, antrenörünün egzersiz seçimini ve programı mevcut kısıtlamalarına göre değerlendirmesine yardımcı olur. Sağlık bilgisi paylaşmak zorunda değilsin.',
              style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.5),
            )),
          ]),
        ),
        const SizedBox(height: 13),
        ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 15),
          childrenPadding: const EdgeInsets.fromLTRB(15, 0, 15, 15),
          backgroundColor: AppTheme.panel,
          collapsedBackgroundColor: AppTheme.panel,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: AppTheme.line)),
          collapsedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: AppTheme.line)),
          leading: const Icon(Icons.privacy_tip_outlined, color: AppTheme.lime),
          title: const Text('Sağlık verileri nasıl kullanılır?', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          subtitle: const Text('Açık rıza metnini görüntüle', style: TextStyle(color: AppTheme.muted, fontSize: 12)),
          children: const [Text(
            'Açık rıza metni: Kalp-dolaşım, tansiyon, solunum, diyabet, sakatlık, eklem-bel-sırt sorunları, ameliyat, düzenli ilaç kullanımı ve doktor kısıtlamaları gibi tarafımdan gönüllü olarak paylaşılan sağlık bilgilerimin; antrenman güvenliğimin değerlendirilmesi, uygun olmayan hareketlerden kaçınılması ve egzersiz programımın mevcut kısıtlamalarıma göre uyarlanması amacıyla HeadtoHead Fitness tarafından işlenmesine açık rıza veriyorum. Bu bilgiler teşhis veya tedavi amacıyla kullanılmaz. Sağlık bilgisi paylaşmak zorunlu değildir; açık rıza vermemem üyelik hizmetinin diğer unsurlarından yararlanmamı engellemez. Açık rızamı geleceğe etkili olarak geri alabileceğimi ve talebimi h2hfitness.destek@gmail.com adresine iletebileceğimi biliyorum.',
            style: TextStyle(color: Colors.white70, height: 1.5, fontSize: 12),
          )],
        ),
        const SizedBox(height: 10),
        if (_ageLoading)
          const _MissingDocumentCard(
            title: 'Yaş doğrulama durumu kontrol ediliyor',
            detail: 'Lütfen birkaç saniye bekle.',
          )
        else if (_ageStatus != 'adult_review_recorded')
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(color: AppTheme.panel, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppTheme.line)),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Sağlık verisi paylaşımı için yaş doğrulaması gerekli', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              SizedBox(height: 5),
              Text('Yaş doğrulaması tamamlanana kadar sağlık bilgisi paylaşmadan kayıt olabilirsin. Bu alan açık rıza gerektirir.', style: TextStyle(color: AppTheme.muted, fontSize: 12, height: 1.4)),
            ]),
          )
        else
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(color: AppTheme.panel, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppTheme.line)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Sağlık bilgilerini paylaşmak ister misin?', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 5),
              const Text('Bu tercih isteğe bağlıdır. Açık rıza vermeden sağlık yanıtların kaydedilmez.', style: TextStyle(color: AppTheme.muted, fontSize: 12, height: 1.4)),
              const SizedBox(height: 10),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _healthConsent,
                activeColor: AppTheme.lime,
                title: const Text('Sağlık verilerimin işlenmesine açık rıza veriyorum', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                onChanged: (value) => setState(() {
                  _healthConsent = value;
                  if (!value) {
                    for (final key in _conditions.keys) { _conditions[key] = false; }
                    _otherHealth.clear();
                  }
                }),
              ),
            ]),
          ),
        if (_healthConsent) ...[
          const SizedBox(height: 13),
          const Text('Sana uygun olanları seçebilirsin', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 9),
          _healthOption('heart_condition', 'Kalp veya dolaşım sistemi', 'Egzersizini etkileyebilecek bir durum', Icons.favorite_border),
          _healthOption('blood_pressure', 'Tansiyon', 'Tansiyonla ilgili bir durum veya takip', Icons.monitor_heart_outlined),
          _healthOption('diabetes', 'Diyabet', 'Egzersiz planında dikkate alınmasını istediğin bilgi', Icons.bloodtype_outlined),
          _healthOption('asthma', 'Solunum sistemi', 'Astım veya benzeri bir solunum durumu', Icons.air),
          _healthOption('joint_back_issue', 'Eklem, bel veya sırt', 'Ağrı, sakatlık veya hareket kısıtlılığı', Icons.accessibility_new),
          _healthOption('regular_medication', 'Düzenli ilaç kullanımı', 'Egzersiz sırasında dikkate alınması gereken durum', Icons.medication_outlined),
          _healthOption('other_condition', 'Başka bir sağlık bilgisi', 'İstersen kısa bir açıklama ekleyebilirsin', Icons.add_circle_outline),
          if (_conditions['other_condition'] == true) ...[
            const SizedBox(height: 3),
            TextField(
              controller: _otherHealth,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'İsteğe bağlı kısa açıklama', hintText: 'Antrenörünün bilmesi gereken kısıtlama...'),
            ),
          ],
          const SizedBox(height: 4),
          _healthOption('none', 'Belirteceğim bir durum yok', 'Bu aşamada sağlık bilgisi paylaşmıyorum', Icons.check_circle_outline),
          _healthOption('prefer_not_to_say', 'Belirtmek istemiyorum', 'Sağlık bilgilerimi paylaşmamayı tercih ediyorum', Icons.lock_outline),
        ],
        const SizedBox(height: 24),
        _sectionTitle('03', 'Sözleşme ve bilgilendirme', 'Metinleri açıp okuyabilir, ardından kabulünü bildirebilirsin.'),
        if (_contractText == null || _contractText!.trim().length < 200)
          const _MissingDocumentCard(title: 'Üyelik sözleşmesi bulunamadı', detail: 'İşletme yöneticisinin sözleşme metnini tanımlaması gerekiyor.')
        else
          _LegalDocumentCard(
            icon: Icons.description_outlined,
            title: 'Üyelik ve hizmet sözleşmesi',
            version: _contractVersion ?? '—',
            content: _contractText!,
            value: _contractAccepted,
            onChanged: (value) => setState(() => _contractAccepted = value),
            checkboxLabel: 'Üyelik sözleşmesini okudum ve kabul ediyorum.',
          ),
        const SizedBox(height: 10),
        if (_kvkkLoading)
          const _MissingDocumentCard(title: 'Aydınlatma metni yükleniyor', detail: 'Lütfen birkaç saniye bekle.')
        else if (_kvkkLoadError != null || _kvkkNotice == null || _kvkkNotice!.trim().length < 100)
          _MissingDocumentCard(title: 'KVKK metni yüklenemedi', detail: _kvkkLoadError ?? 'İşletme aydınlatma metnini henüz tanımlamamış.')
        else
          _LegalDocumentCard(
            icon: Icons.verified_user_outlined,
            title: 'KVKK aydınlatma metni',
            version: _kvkkVersion ?? '—',
            content: _kvkkNotice!,
            value: _kvkk,
            onChanged: (value) => setState(() => _kvkk = value),
            checkboxLabel: 'KVKK aydınlatma metnini okudum.',
          ),
        const SizedBox(height: 14),
        TextField(
          controller: _signature,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Ad soyad',
            hintText: 'Sözleşme kabulü için adını yaz',
            prefixIcon: Icon(Icons.draw_outlined),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 13),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(color: const Color(0xFF3A2028), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF8A3B49))),
            child: Row(children: [
              const Icon(Icons.error_outline, color: Color(0xFFFF8792)),
              const SizedBox(width: 9),
              Expanded(child: Text(_error!, style: const TextStyle(color: Color(0xFFFFC4CA), fontSize: 13))),
            ]),
          ),
        ],
        const SizedBox(height: 22),
        FilledButton.icon(
          onPressed: _busy ? null : _save,
          icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.navy)) : const Icon(Icons.arrow_forward_rounded),
          label: Text(_busy ? 'Kaydediliyor...' : 'Onayla ve devam et'),
        ),
        const SizedBox(height: 8),
        const Text('Sağlık bilgisi paylaşma tercihin isteğe bağlıdır. Üyelik sözleşmesi ve KVKK bilgilendirmesi ayrı ayrı değerlendirilir.', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.muted, fontSize: 11, height: 1.4)),
      ],
    ),
  );

  Widget _progressPill(String number, String label, bool active) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: active ? AppTheme.lime.withValues(alpha: .28) : AppTheme.line),
      ),
      child: Column(children: [
        Text(
          number,
          style: const TextStyle(
            color: AppTheme.lime,
            fontSize: 10,
            fontWeight: FontWeight.w900,
            fontFamily: AppTheme.displayFont,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 8.5, color: Colors.white70, fontWeight: FontWeight.w700),
        ),
      ]),
    ),
  );
}

class _LegalDocumentCard extends StatelessWidget {
  const _LegalDocumentCard({required this.icon, required this.title, required this.version, required this.content, required this.value, required this.onChanged, required this.checkboxLabel});
  final IconData icon;
  final String title, version, content, checkboxLabel;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(color: AppTheme.panel, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppTheme.line)),
    child: Column(children: [
      ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 15),
        childrenPadding: const EdgeInsets.fromLTRB(15, 0, 15, 15),
        leading: Icon(icon, color: AppTheme.lime),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        subtitle: Text('Sürüm $version • Görüntülemek için dokun', style: const TextStyle(color: AppTheme.muted, fontSize: 11)),
        children: [SelectableText(content, style: const TextStyle(fontSize: 12, color: Colors.white70, height: 1.5))],
      ),
      const Divider(height: 1),
      CheckboxListTile(
        value: value,
        onChanged: (next) => onChanged(next ?? false),
        activeColor: AppTheme.lime,
        checkColor: AppTheme.navy,
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(checkboxLabel, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      ),
    ]),
  );
}

class _MissingDocumentCard extends StatelessWidget {
  const _MissingDocumentCard({required this.title, required this.detail});
  final String title, detail;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: AppTheme.panel, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFF6D5630))),
    child: Row(children: [
      const Icon(Icons.info_outline, color: Color(0xFFFFC76A)),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 3),
        Text(detail, style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
      ])),
    ]),
  );
}
