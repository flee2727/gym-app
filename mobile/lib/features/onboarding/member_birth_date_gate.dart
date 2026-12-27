import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/mix4_ui.dart';

class MemberBirthDateGate extends StatefulWidget {
  const MemberBirthDateGate({
    super.key,
    required this.loadSaved,
    required this.saveDate,
    required this.onSignOut,
    required this.child,
  });

  final Future<bool> Function() loadSaved;
  final Future<void> Function(DateTime) saveDate;
  final VoidCallback onSignOut;
  final Widget child;

  @override
  State<MemberBirthDateGate> createState() => _MemberBirthDateGateState();
}

class _MemberBirthDateGateState extends State<MemberBirthDateGate> {
  late Future<bool> _saved;
  DateTime? _birthDate;
  bool _completed = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _saved = widget.loadSaved();
  }

  Future<void> _chooseDate() async {
    final now = DateTime.now().toUtc().add(const Duration(hours: 3));
    final selected = await showDatePicker(
      context: context,
      helpText: 'Doğum tarihini seç',
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDate: _birthDate,
      initialEntryMode: DatePickerEntryMode.input,
    );
    if (mounted && selected != null) {
      setState(() {
        _birthDate = selected;
        _error = null;
      });
    }
  }

  Future<void> _save() async {
    final date = _birthDate;
    if (date == null || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.saveDate(date);
      if (mounted) setState(() => _completed = true);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Doğum tarihi kaydedilemedi. Tekrar dene.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_completed) return widget.child;
    return FutureBuilder<bool>(
      future: _saved,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(
                  semanticsLabel: 'Üye bilgileri yükleniyor'),
            ),
          );
        }
        if (snapshot.data == true) return widget.child;
        final date = _birthDate;
        return Scaffold(
          appBar: mix4AppBar(
            title: 'Üye kaydı',
            eyebrow: 'H2H FITNESS',
            icon: Icons.cake_outlined,
          ),
          body: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const Mix4PageHeader(
                eyebrow: 'ÜYE BİLGİLERİ',
                title: 'Doğum tarihin',
                subtitle: 'Devam etmek için doğum tarihini gir. '
                    'Bu bilgi salonun yaş doğrulamasının yerine geçmez.',
              ),
              const SizedBox(height: 20),
              if (snapshot.hasError) ...[
                const Text('Doğum tarihi bilgisi kontrol edilemedi.'),
                TextButton(
                  onPressed: () => setState(() {
                    _saved = widget.loadSaved();
                  }),
                  child: const Text('Tekrar dene'),
                ),
              ] else ...[
                OutlinedButton.icon(
                  onPressed: _saving ? null : _chooseDate,
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(date == null
                      ? 'Doğum tarihini gir'
                      : MaterialLocalizations.of(context).formatFullDate(date)),
                ),
                const SizedBox(height: 12),
                if (_error != null) ...[
                  Text(_error!, style: const TextStyle(color: AppTheme.danger)),
                  const SizedBox(height: 8),
                ],
                FilledButton(
                  onPressed: date == null || _saving ? null : _save,
                  child: Text(_saving ? 'Kaydediliyor…' : 'Kaydet ve devam et'),
                ),
              ],
              const SizedBox(height: 16),
              TextButton.icon(
                onPressed: _saving ? null : widget.onSignOut,
                icon: const Icon(Icons.logout),
                label: const Text('Çıkış yap'),
              ),
            ],
          ),
        );
      },
    );
  }
}
