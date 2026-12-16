import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../member/member_tabs_screen.dart';
import 'onboarding_repository.dart';

const String _membershipContractText = r'''# SPOR SALONU ÜYELİK VE HİZMET SÖZLEŞMESİ — TASLAK

HUKUKİ İNCELEME GEREKTİRİR. Bu metin örnek taslaktır; gerçek kullanımdan önce işletme bilgileri doldurulmalı ve Türkiye'de yetkin bir hukukçu tarafından incelenmelidir.

1. Taraflar
İşletme: [Ticaret unvanı], [MERSİS/VKN], [adres], [iletişim].
Üye: Uygulamada kayıt sırasında beyan edilen ad-soyad ve iletişim bilgileri.

2. Sözleşmenin konusu
İşletme tarafından üyeye, seçilen üyelik paketi kapsamında spor alanı ve pakette açıkça belirtilen hizmetlere erişim sağlanmasının koşullarını düzenler. Pakete dahil olmayan kişisel antrenörlük, özel ders ve ek hizmetler ayrıca ücretlendirilebilir; ücret ve kapsam üyeye önceden bildirilir.

3. Üyelik süresi ve ücret
Paket adı, başlangıç ve bitiş tarihi, toplam ücret, ödeme yöntemi ve varsa taksit bilgisi üyeye ödeme öncesinde gösterilir. İşletme, üyelik kapsamını veya ücretini devam eden dönem için tek taraflı ve geriye dönük değiştiremez. Vergiler ve ek ücretler ödeme öncesinde açıkça belirtilir.

4. Kullanım kuralları
Üye, tesis kurallarına, ekipman kullanım talimatlarına ve çalışanların makul güvenlik yönlendirmelerine uyar. Ekipman amacı dışında kullanılmamalı; arıza veya güvenlik riski personele bildirilmelidir. Üye, başkalarının güvenliğini ve mahremiyetini gözetir.

5. Sağlık ve egzersiz güvenliği
Üye, egzersiz yapmasını etkileyebilecek durumları doğru ve güncel şekilde bildirmelidir. Sağlık formu tanı veya tedavi yerine geçmez. Egzersiz sırasında rahatsızlık hissedilirse çalışma durdurulmalı ve gerektiğinde sağlık profesyoneline başvurulmalıdır. İşletme personeli hekim değerlendirmesi yerine geçecek teşhis veya tedavi sunmaz.

6. Dondurma, iptal ve cayma
Üyelik dondurma koşulları, azami süre, belge gerekliliği ve ücret etkisi işletmenin onaylı paket koşullarında ayrıca gösterilir. Üye talepleri uygulama üzerinden iletebilir; talep, işletme tarafından yazılı olarak sonuçlandırılır. Kanundan doğan cayma, fesih, bedel iadesi ve tüketici başvuru hakları saklıdır. Bu sözleşme bu hakları ortadan kaldıracak şekilde yorumlanamaz.

7. Rezervasyonlar
Grup dersleri ve kişisel antrenman randevuları kontenjan ve uygunluk durumuna bağlıdır. İptal ve katılmama süreleri rezervasyon sırasında açıkça bildirilir. İşletme, iptal edilen veya değiştirilen dersleri üyeye makul süre önce duyurur.

8. Kişisel veriler
Üyenin kimlik, iletişim, üyelik ve kullanım verileri yalnızca belirli, açık ve meşru amaçlarla; gerekli olduğu ölçüde ve uygun güvenlik tedbirleriyle işlenir. Sağlık verileri özel nitelikli kişisel veridir ve üyelik sözleşmesinden ayrı, açık ve geçerli hukuki şartlara dayanılarak işlenir. KVKK aydınlatma metni ve gerekiyorsa açık rıza metni üyeye ayrıca sunulur. Bu sözleşmedeki imza, tek başına sağlık verisi işleme rızası sayılmaz.

9. Görüntü, iletişim ve tanıtım
Üyenin fotoğrafı, videosu veya tanıtım amaçlı görseli; hizmetin sunulması için zorunlu olmadıkça ayrı ve özgür iradeye dayalı izin olmadan tanıtım amacıyla kullanılmaz. Ticari elektronik ileti izinleri ayrıca alınır ve geri alınabilir.

10. Sorumluluk ve mücbir sebepler
Taraflar, yürürlükteki mevzuatın izin verdiği ölçüde kendi kusurlarından kaynaklanan zararlardan sorumludur. İşletme, kanunen sorumlu olduğu hallerde sorumluluğunu bu metinle ortadan kaldıramaz. Mücbir sebep halinde taraflar birbirini bilgilendirir ve makul çözüm yollarını değerlendirir.

11. Şikâyet ve uyuşmazlık
Üye, talep ve şikâyetlerini uygulama, [e-posta] veya [telefon] üzerinden iletebilir. Tüketicinin kanundan doğan başvuru hakları ve yetkili tüketici hakem heyeti/mahkemesi başvuru yolları saklıdır.

12. Yürürlük ve kabul
Üye, sözleşme metnini ve seçtiği paketin koşullarını inceleyebileceği şekilde kendisine sunulduktan sonra kabul beyanında bulunur. Sözleşmenin sürümü, metin özeti/hash değeri, kabul zamanı ve kabul yöntemi kayıt altına alınır. Üyeye kabul ettiği metnin bir kopyası kalıcı olarak sunulur.

İşletme yetkilisi: [Ad-soyad / unvan]
Üye: [Ad-soyad]
Sözleşme sürümü: [Sürüm]
Kabul tarihi: [Tarih-saat]''';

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
  bool _kvkk = false, _healthConsent = false, _busy = false, _kvkkLoading = true;
  String _sportHistory = 'never';
  String? _kvkkNotice;
  String? _kvkkVersion;
  String? _kvkkLoadError;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadKvkkNotice();
  }

  Future<void> _loadKvkkNotice() async {
    try {
      final rows = await Supabase.instance.client.from('gym_settings')
          .select('kvkk_notice,kvkk_notice_version').order('created_at').limit(1);
      if (rows.isNotEmpty) {
        final row = rows.first;
        _kvkkNotice = row['kvkk_notice'] as String?;
        _kvkkVersion = row['kvkk_notice_version'] as String?;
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
    if (_kvkkLoading || _kvkkNotice == null || _kvkkNotice!.trim().length < 100 || _kvkkVersion == null) {
      setState(() => _error = 'İşletme henüz geçerli KVKK aydınlatma metnini tanımlamadı. Kayıt tamamlanamaz.');
      return;
    }
    if (!_kvkk || _signature.text.trim().length < 3) {
      setState(() => _error = 'KVKK aydınlatma metnini onayla ve adını imza alanına yaz.');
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
        kvkkVersion: _kvkkVersion!,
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
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const Text('Üyelik sözleşmesi taslağını oku'),
        children: [Padding(padding: const EdgeInsets.only(bottom: 12), child: SelectableText(_membershipContractText))],
      ),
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
