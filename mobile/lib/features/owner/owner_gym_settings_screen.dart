import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class OwnerGymSettingsScreen extends StatefulWidget {
  const OwnerGymSettingsScreen({super.key});
  @override
  State<OwnerGymSettingsScreen> createState() => _OwnerGymSettingsScreenState();
}

class _OwnerGymSettingsScreenState extends State<OwnerGymSettingsScreen> {
  final _client = Supabase.instance.client;
  final _name = TextEditingController();
  final _capacity = TextEditingController();
  final _freezeDays = TextEditingController();
  final _phone = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  String? _rowId;

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _name.dispose(); _capacity.dispose(); _freezeDays.dispose(); _phone.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final rows = await _client.from('gym_settings')
          .select('id,gym_name,contact_phone,capacity,freeze_limit_days')
          .order('created_at').limit(1);
      if (rows.isNotEmpty) {
        final row = rows.first;
        _rowId = row['id'] as String;
        _name.text = row['gym_name'] as String? ?? '';
        _phone.text = row['contact_phone'] as String? ?? '';
        _capacity.text = row['capacity'].toString();
        _freezeDays.text = row['freeze_limit_days'].toString();
      } else {
        _name.text = 'Gym App'; _phone.clear(); _capacity.text = '100'; _freezeDays.text = '30';
      }
    } catch (_) {
      if (mounted) _message('Salon ayarları yüklenemedi.');
    } finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _save() async {
    final capacity = int.tryParse(_capacity.text);
    final freezeDays = int.tryParse(_freezeDays.text);
    if (_name.text.trim().isEmpty || capacity == null || capacity < 1 || freezeDays == null || freezeDays < 0) {
      _message('Salon adı, pozitif kapasite ve geçerli dondurma sınırı girin.');
      return;
    }
    setState(() => _saving = true);
    try {
      final phone = _phone.text.trim();
    if (phone.isNotEmpty && !RegExp(r'^[+0-9() .-]{7,24}
        'capacity': capacity,
        'freeze_limit_days': freezeDays,
      };
      if (_rowId == null) {
        final row = await _client.from('gym_settings').insert(values).select('id').single();
        _rowId = row['id'] as String;
      } else {
        await _client.from('gym_settings').update(values).eq('id', _rowId!);
      }
      if (mounted) _message('Salon ayarları kaydedildi.');
    } catch (_) {
      if (mounted) _message('Ayarlar kaydedilemedi. İşletme yetkisini kontrol edin.');
    } finally { if (mounted) setState(() => _saving = false); }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Salon ayarları')),
    body: _loading ? const Center(child: CircularProgressIndicator()) : ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('İşletme bilgileri', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'Salon adı', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Salon iletişim telefonu', hintText: '+90 5xx xxx xx xx', border: OutlineInputBorder(), helperText: 'Üyeler Profilim ekranında bu numarayı görebilir.')),
        const SizedBox(height: 12),
        TextField(controller: _capacity, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Aynı anda maksimum kişi kapasitesi', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _freezeDays, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Üyelik dondurma üst sınırı (gün)', border: OutlineInputBorder())),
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
).hasMatch(phone)) {
      _message('Geçerli bir salon telefon numarası girin.');
      return;
    }
    setState(() => _saving = true);
    try {
      final values = {
        'gym_name': _name.text.trim(),
        'contact_phone': phone.isEmpty ? null : phone,
        'capacity': capacity,
        'freeze_limit_days': freezeDays,
      };
      if (_rowId == null) {
        final row = await _client.from('gym_settings').insert(values).select('id').single();
        _rowId = row['id'] as String;
      } else {
        await _client.from('gym_settings').update(values).eq('id', _rowId!);
      }
      if (mounted) _message('Salon ayarları kaydedildi.');
    } catch (_) {
      if (mounted) _message('Ayarlar kaydedilemedi. İşletme yetkisini kontrol edin.');
    } finally { if (mounted) setState(() => _saving = false); }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Salon ayarları')),
    body: _loading ? const Center(child: CircularProgressIndicator()) : ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('İşletme bilgileri', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'Salon adı', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _capacity, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Aynı anda maksimum kişi kapasitesi', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _freezeDays, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Üyelik dondurma üst sınırı (gün)', border: OutlineInputBorder())),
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
