import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/mix4_ui.dart';

class OwnerGymSettingsScreen extends StatefulWidget {
  const OwnerGymSettingsScreen({super.key});
  @override
  State<OwnerGymSettingsScreen> createState() => _OwnerGymSettingsScreenState();
}

class _OwnerGymSettingsScreenState extends State<OwnerGymSettingsScreen> {
  final _client = Supabase.instance.client;
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _capacity = TextEditingController();
  final _freezeDays = TextEditingController();
  final _kvkkNotice = TextEditingController();
  final _kvkkVersion = TextEditingController(text: 'v1');
  final _contractText = TextEditingController();
  final _contractVersion = TextEditingController(text: 'draft-v1');
  bool _loading = true;
  bool _saving = false;
  String? _rowId;
  String _originalKvkkNotice = '';
  String _originalKvkkVersion = 'v1';
  String _originalContractText = '';
  String _originalContractVersion = 'draft-v1';

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() {
    _name.dispose(); _phone.dispose(); _capacity.dispose(); _freezeDays.dispose();
    _kvkkNotice.dispose(); _kvkkVersion.dispose();
    _contractText.dispose(); _contractVersion.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final rows = await _client.from('gym_settings')
          .select('id,gym_name,contact_phone,capacity,freeze_limit_days,kvkk_notice,kvkk_notice_version,membership_contract_text,membership_contract_version')
          .order('created_at').limit(1);
      if (rows.isNotEmpty) {
        final row = rows.first;
        _rowId = row['id'] as String;
        _name.text = row['gym_name'] as String? ?? '';
        _phone.text = row['contact_phone'] as String? ?? '';
        _capacity.text = row['capacity'].toString();
        _freezeDays.text = row['freeze_limit_days'].toString();
        _kvkkNotice.text = row['kvkk_notice'] as String? ?? '';
        _kvkkVersion.text = row['kvkk_notice_version'] as String? ?? 'v1';
        _contractText.text = row['membership_contract_text'] as String? ?? '';
        _contractVersion.text = row['membership_contract_version'] as String? ?? 'draft-v1';
        _originalKvkkNotice = _kvkkNotice.text;
        _originalKvkkVersion = _kvkkVersion.text;
        _originalContractText = _contractText.text;
        _originalContractVersion = _contractVersion.text;
      } else {
        _name.text = 'Gym App';
        _phone.clear();
        _capacity.text = '100';
        _freezeDays.text = '30';
        _kvkkNotice.clear();
        _kvkkVersion.text = 'v1';
        _contractText.clear();
        _contractVersion.text = 'draft-v1';
        _originalKvkkNotice = '';
        _originalKvkkVersion = 'v1';
        _originalContractText = '';
        _originalContractVersion = 'draft-v1';
      }
    } catch (_) {
      if (mounted) _message('Salon ayarları yüklenemedi. Gerekli migration durumunu kontrol edin.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    final capacity = int.tryParse(_capacity.text);
    final freezeDays = int.tryParse(_freezeDays.text);
    final phone = _phone.text.trim();
    final notice = _kvkkNotice.text.trim();
    final noticeVersion = _kvkkVersion.text.trim();
    final contractText = _contractText.text.trim();
    final contractVersion = _contractVersion.text.trim();
    if (_name.text.trim().isEmpty || capacity == null || capacity < 1 ||
        freezeDays == null || freezeDays < 0) {
      _message('Salon adı, pozitif kapasite ve geçerli dondurma sınırı girin.');
      return;
    }
    if (phone.isNotEmpty && !RegExp(r'^[+0-9() .-]{7,24}$').hasMatch(phone)) {
      _message('Geçerli bir salon telefon numarası girin.');
      return;
    }
    if (noticeVersion.isEmpty || noticeVersion.length > 32) {
      _message('KVKK sürümü 1–32 karakter olmalı.');
      return;
    }
    if (notice.isNotEmpty && (notice.length < 100 || notice.length > 20000)) {
      _message('KVKK metni en az 100 karakter olmalı; sürüm 1–32 karakter olmalı.');
      return;
    }
    if (_originalKvkkNotice.isNotEmpty && notice != _originalKvkkNotice && noticeVersion == _originalKvkkVersion) {
      _message('KVKK metni değişti. Üyelerin yeniden onaylaması için sürüm numarasını da artırın.');
      return;
    }
    if (_originalContractText.isNotEmpty && contractText != _originalContractText && contractVersion == _originalContractVersion) {
      _message('Sözleşme metni değişti. Üyelerin yeniden kabul etmesi için sürüm numarasını da artırın.');
      return;
    }
    if (contractVersion.isEmpty || contractVersion.length > 40) {
      _message('Sözleşme sürümü 1–40 karakter olmalı.');
      return;
    }
    if (contractText.isNotEmpty && (contractText.length < 200 || contractText.length > 30000)) {
      _message('Sözleşme metni en az 200 karakter olmalı; sürüm 1–40 karakter olmalı.');
      return;
    }
    setState(() => _saving = true);
    try {
      final values = {
        'gym_name': _name.text.trim(),
        'contact_phone': phone.isEmpty ? null : phone,
        'capacity': capacity,
        'freeze_limit_days': freezeDays,
        'kvkk_notice': notice.isEmpty ? null : notice,
        'kvkk_notice_version': noticeVersion.isEmpty ? 'v1' : noticeVersion,
        'membership_contract_text': contractText.isEmpty ? null : contractText,
        'membership_contract_version': contractVersion.isEmpty ? 'draft-v1' : contractVersion,
      };
      if (_rowId == null) {
        final row = await _client.from('gym_settings').insert(values).select('id').single();
        _rowId = row['id'] as String;
      } else {
        await _client.from('gym_settings').update(values).eq('id', _rowId!);
      }
      _originalKvkkNotice = notice;
      _originalKvkkVersion = noticeVersion.isEmpty ? 'v1' : noticeVersion;
      _originalContractText = contractText;
      _originalContractVersion = contractVersion.isEmpty ? 'draft-v1' : contractVersion;
      if (mounted) _message('Salon ayarları kaydedildi.');
    } catch (_) {
      if (mounted) _message('Ayarlar kaydedilemedi. Salon sahibi yetkisini ve migration durumunu kontrol edin.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: mix4AppBar(
      title: 'Salon ayarları',
      eyebrow: 'SALON SAHİBİ',
      icon: Icons.tune_rounded,
    ),
    body: _loading ? const Center(child: CircularProgressIndicator()) : ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
      children: [
        const Mix4PageHeader(
          eyebrow: 'İŞLETME',
          title: 'Ayarlar',
          subtitle: 'Salon bilgileri, KVKK metni ve üyelik sözleşmesini yönet.',
        ),
        const SizedBox(height: 20),
        const Mix4SectionTitle(title: 'İşletme bilgileri'),
        const SizedBox(height: 10),
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'Salon adı', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Salon iletişim telefonu',
            hintText: '+90 5xx xxx xx xx',
            border: OutlineInputBorder(),
            helperText: 'Üyeler Profilim ekranında bu numarayı görebilir ve arayabilir.',
          ),
        ),
        const SizedBox(height: 12),
        TextField(controller: _capacity, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Aynı anda maksimum kişi kapasitesi', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _freezeDays, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Üyelik dondurma üst sınırı (gün)', border: OutlineInputBorder())),
        const SizedBox(height: 24),
        const Mix4SectionTitle(title: 'KVKK aydınlatma metni'),
        const SizedBox(height: 6),
        const Text('İşletmenin gerçek veri sorumlusu bilgilerini, veri işleme amaçlarını, hukuki sebepleri, saklama sürelerini ve başvuru yöntemlerini içeren hukukçu onaylı metni buraya ekleyin. Örnek metin yerine kendi metninizi kullanın.'),
        const SizedBox(height: 12),
        TextField(controller: _kvkkVersion, decoration: const InputDecoration(labelText: 'Metin sürümü', hintText: 'v1.0', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(
          controller: _kvkkNotice,
          minLines: 8,
          maxLines: 16,
          decoration: const InputDecoration(
            labelText: 'KVKK aydınlatma metni',
            hintText: 'İşletmenizin onaylı KVKK aydınlatma metnini buraya yapıştırın.',
            alignLabelWithHint: true,
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 24),
        const Mix4SectionTitle(title: 'Üyelik sözleşmesi'),
        const SizedBox(height: 6),
        const Text('İşletmenize ait gerçek sözleşme metnini ekleyin. Ücret, iptal, dondurma, hizmet kapsamı ve işletme bilgilerini açıkça belirtin; hukukçu incelemesinden geçirin.'),
        const SizedBox(height: 12),
        TextField(controller: _contractVersion, decoration: const InputDecoration(labelText: 'Sözleşme sürümü', hintText: 'v1.0', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(
          controller: _contractText,
          minLines: 10,
          maxLines: 20,
          decoration: const InputDecoration(
            labelText: 'Üyelik sözleşmesi tam metni',
            hintText: 'İşletmenizin onaylı üyelik sözleşmesini buraya yapıştırın.',
            alignLabelWithHint: true,
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: const Icon(Icons.save_outlined),
          label: Text(_saving ? 'Kaydediliyor…' : 'Ayarları kaydet'),
        ),
      ],
    ),
  );
}
