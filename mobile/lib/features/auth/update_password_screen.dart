import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import 'auth_providers.dart';

class UpdatePasswordScreen extends ConsumerStatefulWidget {
  const UpdatePasswordScreen({super.key, this.invalidLink = false});

  final bool invalidLink;

  @override
  ConsumerState<UpdatePasswordScreen> createState() =>
      _UpdatePasswordScreenState();
}

class _UpdatePasswordScreenState extends ConsumerState<UpdatePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).updatePassword(_password.text);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString().contains('same_password')
              ? 'Yeni şifren eski şifrenle aynı olamaz.'
              : 'Şifre güncellenemedi. Bağlantıyı yeniden açıp tekrar dene.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _backToSignIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).cancelPasswordRecovery();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Oturum kapatılamadı. Tekrar dene.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppTheme.accentSoft, AppTheme.canvas, AppTheme.panelRaised],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppTheme.panel,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppTheme.line),
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Icon(Icons.lock_reset_rounded,
                            size: 40, color: AppTheme.accent),
                        const SizedBox(height: 18),
                        Text(
                          widget.invalidLink
                              ? 'E-posta bağlantısı doğrulanamadı'
                              : 'Yeni şifreni belirle',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppTheme.accent,
                            fontFamily: 'BarlowCondensed',
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                            height: 1.05,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.invalidLink
                              ? 'Giriş ekranına dönüp yeni bir bağlantı iste.'
                              : 'E-posta bağlantın doğrulandı. Hesabın için yeni bir şifre oluştur.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: AppTheme.muted, height: 1.45),
                        ),
                        const SizedBox(height: 24),
                        if (!widget.invalidLink) ...[
                          TextFormField(
                            controller: _password,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'Yeni şifre',
                              prefixIcon: Icon(Icons.lock_outline),
                            ),
                            validator: (value) =>
                                value == null || value.length < 8
                                    ? 'Şifre en az 8 karakter olmalı.'
                                    : null,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _confirmation,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'Yeni şifre tekrar',
                              prefixIcon: Icon(Icons.lock_outline),
                            ),
                            validator: (value) => value != _password.text
                                ? 'Şifreler eşleşmiyor.'
                                : null,
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          Text(_error!,
                              style: TextStyle(
                                  color: Theme.of(context).colorScheme.error)),
                        ],
                        const SizedBox(height: 22),
                        if (!widget.invalidLink)
                          FilledButton(
                            onPressed: _busy ? null : _save,
                            child: _busy
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppTheme.onAccent,
                                    ),
                                  )
                                : const Text('ŞİFREMİ GÜNCELLE'),
                          ),
                        TextButton(
                          onPressed: _busy ? null : _backToSignIn,
                          child: const Text('Giriş ekranına dön'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
