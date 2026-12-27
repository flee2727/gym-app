import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/mix4_ui.dart';
import '../../core/widgets/settled_dialog.dart';

class PtBodyCompositionScreen extends StatefulWidget {
  const PtBodyCompositionScreen({
    super.key,
    required this.memberId,
    required this.memberName,
  });

  final String memberId;
  final String memberName;

  @override
  State<PtBodyCompositionScreen> createState() =>
      _PtBodyCompositionScreenState();
}

const _methods = {
  'bia': 'Biyoempedans (BIA)',
  'dxa': 'DXA',
  'skinfold': 'Deri kıvrımı',
  'other': 'Diğer / belirtilmemiş',
};

const _fields = [
  (
    key: 'body_fat_percent',
    label: 'Vücut yağ oranı',
    unit: '%',
    min: 1.0,
    max: 75.0
  ),
  (
    key: 'weight_kg',
    label: 'Vücut ağırlığı',
    unit: 'kg',
    min: 20.0,
    max: 500.0
  ),
  (key: 'fat_mass_kg', label: 'Yağ kütlesi', unit: 'kg', min: .01, max: 500.0),
  (
    key: 'fat_free_mass_kg',
    label: 'Yağsız kütle',
    unit: 'kg',
    min: .01,
    max: 500.0
  ),
  (
    key: 'skeletal_muscle_kg',
    label: 'İskelet kası kütlesi',
    unit: 'kg',
    min: .01,
    max: 500.0
  ),
  (
    key: 'total_body_water_l',
    label: 'Toplam vücut suyu',
    unit: 'L',
    min: .01,
    max: 500.0
  ),
  (key: 'waist_cm', label: 'Bel çevresi', unit: 'cm', min: 20.0, max: 300.0),
];

class _PtBodyCompositionScreenState extends State<PtBodyCompositionScreen> {
  late Future<List<Map<String, dynamic>>> _results = _load();
  bool _saving = false;

  Future<List<Map<String, dynamic>>> _load() => Supabase.instance.client
      .from('body_metrics')
      .select(
          'id,recorded_at,note,measurement_method,${_fields.map((field) => field.key).join(',')}')
      .eq('member_id', widget.memberId)
      .not('body_fat_percent', 'is', null)
      .order('recorded_at', ascending: false)
      .limit(60);

  Future<void> _add() async {
    final form = GlobalKey<FormState>();
    final values = <String, dynamic>{};
    var method = 'other';
    final confirmed = await showSettledDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Yağ ölçümü ekle'),
        content: Form(
          key: form,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text(
                  'Cihaz raporundaki sonuçları yaz. Yağ oranı zorunlu. Diğer sonuçlar raporda varsa girilebilir.'),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: method,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Ölçüm yöntemi'),
                items: [
                  for (final entry in _methods.entries)
                    DropdownMenuItem(
                        value: entry.key, child: Text(entry.value)),
                ],
                onChanged: (value) {
                  if (value != null) method = value;
                },
              ),
              for (final field in _fields)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextFormField(
                    decoration: InputDecoration(
                        labelText: field.label, suffixText: field.unit),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    validator: (raw) {
                      final text = raw?.trim() ?? '';
                      if (text.isEmpty)
                        return field.key == 'body_fat_percent'
                            ? 'Yağ oranını gir.'
                            : null;
                      final value = double.tryParse(text.replaceAll(',', '.'));
                      if (value == null ||
                          !value.isFinite ||
                          value < field.min ||
                          value > field.max) {
                        return 'Geçerli bir ölçüm değeri gir.';
                      }
                      return null;
                    },
                    onSaved: (raw) {
                      final value = double.tryParse(
                          (raw ?? '').trim().replaceAll(',', '.'));
                      if (value != null) values[field.key] = value;
                    },
                  ),
                ),
              const SizedBox(height: 8),
              TextFormField(
                decoration: const InputDecoration(
                    labelText: 'Cihaz veya ölçüm notu (isteğe bağlı)'),
                maxLength: 250,
                maxLines: 2,
                onSaved: (raw) {
                  final note = raw?.trim() ?? '';
                  if (note.isNotEmpty) values['note'] = note;
                },
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Vazgeç')),
          FilledButton(
              onPressed: () {
                final state = form.currentState;
                if (state?.validate() != true) return;
                state!.save();
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Kaydet')),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _saving = true);
    try {
      final client = Supabase.instance.client;
      final pt = client.auth.currentUser;
      if (pt == null) throw StateError('Session expired');
      await client.from('body_metrics').insert({
        ...values,
        'member_id': widget.memberId,
        'recorded_by': pt.id,
        'measurement_method': method,
      });
      if (mounted) {
        setState(() => _results = _load());
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Yağ ölçümü kaydedildi.')));
      }
    } catch (error) {
      if (mounted) {
        final blocked = error is PostgrestException && error.code == '42501';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(blocked
                ? 'Kayıt için aktif PT ataması, yetişkin doğrulaması ve ölçüm paylaşım izni gerekiyor.'
                : 'Ölçüm kaydedilemedi. Bağlantını ve sunucu kurulumunu kontrol et.')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Yağ ölçümü'),
          actions: [
            IconButton(
              tooltip: 'Yenile',
              onPressed: () => setState(() => _results = _load()),
              icon: const Icon(Icons.refresh_rounded),
            )
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Mix4PageHeader(
              eyebrow: 'VÜCUT KOMPOZİSYONU',
              title: widget.memberName,
              subtitle:
                  'Cihaz veya saha ölçümlerini kaydet ve geçmiş sonuçları karşılaştır.',
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving ? null : _add,
              icon: const Icon(Icons.add_chart_rounded),
              label: const Text('Yağ ölçümü ekle'),
            ),
            const SizedBox(height: 16),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _results,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done)
                  return const LinearProgressIndicator();
                if (snapshot.hasError)
                  return const Text(
                      'Ölçümler yüklenemedi. Sunucu kurulumunu kontrol et.');
                final rows = snapshot.data ?? [];
                if (rows.isEmpty)
                  return const Text('Henüz görüntülenebilir yağ ölçümü yok.');
                return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final row in rows) _resultCard(context, row),
                    ]);
              },
            ),
          ],
        ),
      );

  Widget _resultCard(BuildContext context, Map<String, dynamic> row) {
    final date =
        DateTime.tryParse(row['recorded_at'] as String? ?? '')?.toLocal();
    final note = row['note'] as String?;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Yağ oranı · %${row['body_fat_percent']}',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(color: AppTheme.lime)),
          const SizedBox(height: 4),
          Text(
              [
                if (date != null)
                  MaterialLocalizations.of(context).formatCompactDate(date),
                if (_methods[row['measurement_method']] case final String label)
                  label,
              ].join(' · '),
              style: const TextStyle(color: AppTheme.muted)),
          const SizedBox(height: 10),
          Wrap(spacing: 12, runSpacing: 6, children: [
            for (final field in _fields.skip(1))
              if (row[field.key] != null)
                Text('${field.label} · ${row[field.key]} ${field.unit}'),
          ]),
          if (note != null && note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(note),
          ],
        ]),
      ),
    );
  }
}
