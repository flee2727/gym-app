import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import 'auth_providers.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});
  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false, _busy = false;
  String _selectedWorkspace = 'member';
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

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
        try {
          final profile = await Supabase.instance.client.from('profiles')
              .select('role').eq('id', Supabase.instance.client.auth.currentUser!.id).maybeSingle();
          final actualRole = profile?['role'] as String?;
          if (actualRole != _selectedWorkspace) {
            throw StateError('Bu hesap seçilen çalışma alanına ait değil. Hesabının doğru alanını seç.');
          }
        } catch (_) {
          await auth.signOut();
          rethrow;
        }
      }
    } catch (e) {
      if (mounted) setState(() => _error = _friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _friendlyError(Object e) {
    final s = e.toString().toLowerCase();
    if (s.contains('bu hesap seçilen çalışma alanına ait değil')) return 'Bu hesap seçilen çalışma alanına ait değil. Doğru rolü seçerek tekrar giriş yap.';
    if (s.contains('invalid login credentials')) return 'E-posta veya şifre hatalı.';
    if (s.contains('user already registered')) return 'Bu e-posta zaten kayıtlı.';
    if (s.contains('password should be')) return 'Şifre en az 8 karakter olmalı.';
    if (s.contains('email address not authorized')) {
      return 'Supabase deneme e-posta servisi bu adresi kabul etmiyor. Şimdilik yalnızca proje ekibindeki doğrulanmış adreslere e-posta gönderebiliyor.';
    }
    if (s.contains('email rate limit') || s.contains('over_email_send_rate_limit')) {
      return 'E-posta gönderim sınırına ulaşıldı. Bir süre bekleyip tekrar dene.';
    }
    return 'İşlem tamamlanamadı. İnternet bağlantısını ve Supabase e-posta ayarlarını kontrol et.';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF142139), AppTheme.navy, Color(0xFF080D17)],
        ),
      ),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 124, height: 124,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.lime,
                        borderRadius: BorderRadius.circular(34),
                        boxShadow: [BoxShadow(color: AppTheme.lime.withValues(alpha: .18), blurRadius: 38, spreadRadius: 2)],
                      ),
                      child: SvgPicture.asset('assets/branding/gym_logo.svg', fit: BoxFit.contain),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text('H2H FITNESS', textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
                  const SizedBox(height: 7),
                  const Text('DAHA GÜÇLÜ BİR SEN', textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.lime, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 2.4)),
                  const SizedBox(height: 30),
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: AppTheme.panel.withValues(alpha: .96),
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: const Color(0xFF2B3B55)),
                      boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 28, offset: Offset(0, 12))],
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text(_register ? 'Aramıza katıl' : 'Tekrar hoş geldin',
                          style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        Text(_register ? 'Hesabını oluştur ve spor yolculuğuna başla.' : 'Hesabına giriş yap ve kaldığın yerden devam et.',
                          style: const TextStyle(color: AppTheme.muted, height: 1.4)),
                        const SizedBox(height: 18),
                        if (!_register) ...[
                          const Text('ÇALIŞMA ALANINI SEÇ', style: TextStyle(color: AppTheme.lime, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: const [
                              _WorkspaceOption(value: 'member', label: 'Üye', icon: Icons.person_outline),
                              _WorkspaceOption(value: 'pt', label: 'PT', icon: Icons.fitness_center),
                              _WorkspaceOption(value: 'dietitian', label: 'Diyetisyen', icon: Icons.restaurant_menu),
                              _WorkspaceOption(value: 'owner', label: 'Yönetici', icon: Icons.dashboard_outlined),
                              _WorkspaceOption(value: 'reception', label: 'Resepsiyon', icon: Icons.qr_code_scanner),
                            ].map((option) => ChoiceChip(
                              avatar: Icon(option.icon, size: 16),
                              label: Text(option.label),
                              selected: _selectedWorkspace == option.value,
                              onSelected: _busy ? null : (_) => setState(() => _selectedWorkspace = option.value),
                            )).toList(),
                          ),
                          const SizedBox(height: 6),
                          const Text('Yetkiler hesabındaki rol ile doğrulanır.', style: TextStyle(color: AppTheme.muted, fontSize: 11)),
                          const SizedBox(height: 12),
                        ],
                        if (_register) ...[
                          TextFormField(controller: _name, textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(labelText: 'Ad soyad', prefixIcon: Icon(Icons.person_outline)),
                            validator: (v) => (v == null || v.trim().length < 2) ? 'Ad soyad gir.' : null),
                          const SizedBox(height: 13),
                        ],
                        TextFormField(controller: _email, keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(labelText: 'E-posta', prefixIcon: Icon(Icons.mail_outline)),
                          validator: (v) => (v == null || !v.contains('@')) ? 'Geçerli e-posta gir.' : null),
                        const SizedBox(height: 13),
                        TextFormField(controller: _password, obscureText: true,
                          decoration: const InputDecoration(labelText: 'Şifre', prefixIcon: Icon(Icons.lock_outline)),
                          validator: (v) => (v == null || v.length < 8) ? 'Şifre en az 8 karakter olmalı.' : null),
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: Theme.of(context).colorScheme.errorContainer, borderRadius: BorderRadius.circular(12)),
                            child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer)),
                          ),
                        ],
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: _busy ? null : _submit,
                          child: _busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.navy))
                            : Text(_register ? 'HESAP OLUŞTUR' : 'GİRİŞ YAP'),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _busy ? null : () => setState(() { _register = !_register; _error = null; }),
                          child: Text(_register ? 'Zaten hesabın var mı? Giriş yap' : 'Hesabın yok mu? Kayıt ol'),
                        ),
                        if (!_register)
                          Center(child: TextButton(
                            onPressed: _busy ? null : () async {
                              if (_email.text.trim().isEmpty) { setState(() => _error = 'Önce e-posta adresini yaz.'); return; }
                              setState(() { _busy = true; _error = null; });
                              try {
                                await ref.read(authRepositoryProvider).resetPassword(_email.text);
                                if (mounted) setState(() => _error = 'Şifre sıfırlama isteği alındı. E-posta kutunu kontrol et.');
                              } catch (e) {
                                if (mounted) setState(() => _error = _friendlyError(e));
                              } finally {
                                if (mounted) setState(() => _busy = false);
                              }
                            },
                            child: const Text('Şifremi unuttum'),
                          )),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text('H2HFİTNESS  •  ANTRENMANIN YENİ MERKEZİ',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.muted, fontSize: 10, letterSpacing: 1.1)),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}


class _WorkspaceOption {
  const _WorkspaceOption({required this.value, required this.label, required this.icon});
  final String value;
  final String label;
  final IconData icon;
}
