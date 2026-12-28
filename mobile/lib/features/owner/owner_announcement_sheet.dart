import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class OwnerAnnouncementSheet extends StatefulWidget {
  const OwnerAnnouncementSheet({super.key, required this.onPublish});

  final Future<void> Function(String title, String body) onPublish;

  @override
  State<OwnerAnnouncementSheet> createState() => _OwnerAnnouncementSheetState();
}

class _OwnerAnnouncementSheetState extends State<OwnerAnnouncementSheet> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _body = TextEditingController();
  bool _publishing = false;
  bool _failed = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    if (_publishing || !_formKey.currentState!.validate()) return;
    setState(() {
      _publishing = true;
      _failed = false;
    });
    try {
      await widget.onPublish(_title.text.trim(), _body.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _publishing = false;
        _failed = true;
      });
    }
  }

  static const _labelStyle = TextStyle(fontWeight: FontWeight.w700);

  Widget _limit(int count) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          'En fazla $count karakter',
          textAlign: TextAlign.end,
          style: const TextStyle(color: AppTheme.muted, fontSize: 12),
        ),
      );

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_publishing,
        child: Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppTheme.controlBorder,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Yeni duyuru',
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Üyelerine kısa ve net bir mesaj yaz.',
                      style: TextStyle(color: AppTheme.muted),
                    ),
                    const SizedBox(height: 20),
                    const Text('Başlık', style: _labelStyle),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _title,
                      readOnly: _publishing,
                      textInputAction: TextInputAction.next,
                      textCapitalization: TextCapitalization.sentences,
                      maxLength: 60,
                      decoration: const InputDecoration(
                        hintText: 'Örn. Hafta sonu çalışma saatleri',
                        counterText: '',
                      ),
                      validator: (value) =>
                          value!.trim().isEmpty ? 'Başlığı yaz.' : null,
                    ),
                    _limit(60),
                    const SizedBox(height: 18),
                    const Text('Duyuru metni', style: _labelStyle),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _body,
                      readOnly: _publishing,
                      minLines: 6,
                      maxLines: 6,
                      maxLength: 500,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Ne oldu, ne zaman, üyeler ne yapmalı?',
                        counterText: '',
                      ),
                      validator: (value) =>
                          value!.trim().isEmpty ? 'Duyuru metnini yaz.' : null,
                    ),
                    _limit(500),
                    if (_failed)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Semantics(
                          liveRegion: true,
                          child: const Text(
                            'Duyuru yayınlanamadı. Tekrar deneyebilirsin.',
                            style: TextStyle(color: AppTheme.danger),
                          ),
                        ),
                      ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: _publishing
                                ? null
                                : () => Navigator.of(context).pop(),
                            child: const Text('Vazgeç',
                                textAlign: TextAlign.center),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: FilledButton(
                            onPressed: _publishing ? null : _publish,
                            child: Text(
                              _publishing ? 'Yayınlanıyor…' : 'Yayınla',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}
