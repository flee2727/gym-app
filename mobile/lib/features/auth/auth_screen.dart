import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'auth_providers.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});
  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}
class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController(), _email = TextEditingController(), _password = TextEditingController();
  bool _register = false, _busy = false;
  String? _error;
  @override
  void dispose() { _name.dispose(); _email.dispose(); _password.dispose(); super.dispose(); }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _busy = true; _error = null; });
    try {
      final auth = ref.read(authRepositoryProvider);
      if (_register) {
        final confirmed = await auth.signUp(fullName: _name.text, email: _email.text, password: _password.text);
        if (mounted && !confirmed) setState(() => _error = 'Kayıt alındı. E-postanı doğrula, ardından giriş yap.');
      } else {
        await auth.signIn(email: _email.text, password: _password.text);
      }
    } catch (e) {
      if (mounted) setState(() => _error = _friendlyError(e));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  String _friendlyError(Object e) {
    final s = e.toString();
    if (s.contains('Invalid login credentials')) return 'E-posta veya şifre hatalı.';
    if (s.contains('User already registered')) return 'Bu e-posta zaten kayıtlı.';
    if (s.contains('Password should be')) return 'Şifre en az 8 karakter olmalı.';
    return 'İşlem tamamlanamadı. Supabase ayarlarını kontrol et.';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440),
        child: Form(key: _formKey, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: SizedBox(
              width: 156,
              height: 156,
              child: SvgPicture.asset('assets/branding/gym_logo.svg', fit: BoxFit.contain),
            ),
          ),
          const SizedBox(height: 16),
          Text(_register ? 'Hesap oluştur' : 'Tekrar hoş geldin',
            textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 28),
          if (_register) ...[
            TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Ad soyad', border: OutlineInputBorder()),
              validator: (v) => (v == null || v.trim().length < 2) ? 'Ad soyad gir.' : null),
            const SizedBox(height: 12),
          ],
          TextFormField(controller: _email, keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'E-posta', border: OutlineInputBorder()),
            validator: (v) => (v == null || !v.contains('@')) ? 'Geçerli e-posta gir.' : null),
          const SizedBox(height: 12),
          TextFormField(controller: _password, obscureText: true,
            decoration: const InputDecoration(labelText: 'Şifre', border: OutlineInputBorder()),
            validator: (v) => (v == null || v.length < 8) ? 'Şifre en az 8 karakter olmalı.' : null),
          if (_error != null) ...[const SizedBox(height: 12), Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))],
          const SizedBox(height: 20),
          FilledButton(onPressed: _busy ? null : _submit,
            child: _busy ? const CircularProgressIndicator() : Text(_register ? 'Kayıt ol' : 'Giriş yap')),
          TextButton(onPressed: _busy ? null : () => setState(() { _register = !_register; _error = null; }),
            child: Text(_register ? 'Giriş yap' : 'Hesap oluştur')),
          if (!_register) TextButton(onPressed: _busy ? null : () async {
            if (_email.text.trim().isEmpty) { setState(() => _error = 'Önce e-posta adresini yaz.'); return; }
            try { await ref.read(authRepositoryProvider).resetPassword(_email.text);
              if (mounted) setState(() => _error = 'Şifre sıfırlama e-postası gönderildi.');
            } catch (e) { if (mounted) setState(() => _error = _friendlyError(e)); }
          }, child: const Text('Şifremi unuttum')),
        ])),
      ),
    ))),
  );
}