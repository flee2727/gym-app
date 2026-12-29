import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/legal_links.dart';
import '../../core/theme/app_theme.dart';
import 'auth_providers.dart';
import 'password_security.dart';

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
  bool _register = false, _busy = false, _readPrivacy = false, _acceptedTerms = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _openLegal(String url, String label) async {
    try {
      final launched = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        setState(() => _error = '$label açılamadı.');
      }
    } catch (_) {
      if (mounted) setState(() => _error = '$label açılamadı.');
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_register && (!_readPrivacy || !_acceptedTerms)) {
      setState(() => _error = 'Devam etmek için aydınlatmayı okuduğunu belirt ve kullanım koşullarını ayrı olarak kabul et.');
      return;
    }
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
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _friendlyError(Object e) {
    if (e is PasswordSecurityException) return e.message;
    final code = e is AuthException ? e.code : null;
    final message = e is AuthException ? e.message.toLowerCase() : '';
    if (code == 'invalid_credentials' || message.contains('invalid login credentials')) {
      return 'E-posta veya şifre hatalı.';
    }
    if (code == 'email_not_confirmed') {
      return 'Giriş yapmadan önce e-postandaki doğrulama bağlantısını aç.';
    }
    if (code == 'user_already_exists' || message.contains('user already registered')) {
      return 'Bu e-posta zaten kayıtlı.';
    }
    if (code == 'weak_password' || message.contains('password should be')) {
      return 'Daha güçlü bir şifre seçip tekrar dene.';
    }
    if (code == 'email_address_not_authorized' || message.contains('email address not authorized')) {
      return 'Supabase deneme e-posta servisi bu adresi kabul etmiyor. Şimdilik yalnızca proje ekibindeki doğrulanmış adreslere e-posta gönderebiliyor.';
    }
    if (code == 'over_email_send_rate_limit' || code == 'over_request_rate_limit' || message.contains('email rate limit')) {
      return 'Çok fazla deneme yapıldı. Bir süre bekleyip tekrar dene.';
    }
    if (message.contains('error sending') && message.contains('email')) {
      return 'Doğrulama e-postası gönderilemedi. Bir süre sonra tekrar dene veya salon yönetimine bildir.';
    }
    if (e is AuthRetryableFetchException || code == 'request_timeout') {
      return 'Sunucudan yanıt alınamadı. Bağlantını kontrol edip tekrar dene.';
    }
    return 'İşlem tamamlanamadı. Tekrar dene. Sorun sürerse salon yönetimine bildir.';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF101A2A), AppTheme.navy, Color(0xFF070B12)],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 28, 22, 28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppTheme.lime,
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.lime.withValues(alpha: 0.16),
                                  blurRadius: 28,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: SvgPicture.asset('assets/branding/gym_logo.svg', fit: BoxFit.contain),
                          ),
                          const SizedBox(width: 12),
                          const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'H2H FITNESS',
                                style: TextStyle(
                                  fontFamily: AppTheme.displayFont,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                'ÜYE GİRİŞİ',
                                style: TextStyle(
                                  color: AppTheme.muted,
                                  fontSize: 8,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 2,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 44),
                      const Text(
                        'Güçlü\nhisset.',
                        style: TextStyle(
                          fontFamily: AppTheme.displayFont,
                          fontSize: 58,
                          height: 0.86,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -3.2,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Antrenmanın, beslenmen ve üyeliğin tek yerde. Kaldığın yerden devam et.',
                        style: TextStyle(color: AppTheme.muted, fontSize: 13, height: 1.65),
                      ),
                      const SizedBox(height: 28),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF182435), Color(0xFF121B29), Color(0xFF0F1723)],
                          ),
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(color: AppTheme.line),
                          boxShadow: const [
                            BoxShadow(color: Colors.black38, blurRadius: 30, offset: Offset(0, 16)),
                          ],
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                _register ? 'Aramıza katıl' : 'Tekrar hoş geldin',
                                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: 24),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                _register
                                    ? 'Hesabını oluştur ve spor yolculuğuna başla.'
                                    : 'Hesabına giriş yap ve kaldığın yerden devam et.',
                                style: const TextStyle(color: AppTheme.muted, height: 1.45, fontSize: 11.5),
                              ),
                              const SizedBox(height: 20),
                              if (_register) ...[
                                const Text(
                                  'Kayıt sırasında ad soyad ve e-posta, hesabın oluşturulması, doğrulanması ve hizmetin güvenli sunulması için işlenir. Verilerin işlenmesi, paylaşılması ve hakların hakkında aşağıdaki aydınlatmayı incele. Sağlık ve pazarlama izni kayıt için zorunlu değildir.',
                                  style: TextStyle(fontSize: 11.5, color: AppTheme.muted, height: 1.45),
                                ),
                                TextButton(
                                  onPressed: () => _openLegal(privacyPolicyUrl, 'KVKK ve gizlilik bilgilendirmesi'),
                                  child: const Text('KVKK ve gizlilik bilgilendirmesi'),
                                ),
                                TextFormField(
                                  controller: _name,
                                  textCapitalization: TextCapitalization.words,
                                  decoration: const InputDecoration(
                                    labelText: 'Ad soyad',
                                    prefixIcon: Icon(Icons.person_outline_rounded),
                                  ),
                                  validator: (v) => (v == null || v.trim().length < 2) ? 'Ad soyad gir.' : null,
                                ),
                                const SizedBox(height: 11),
                              ],
                              TextFormField(
                                controller: _email,
                                keyboardType: TextInputType.emailAddress,
                                decoration: const InputDecoration(
                                  labelText: 'E-posta',
                                  prefixIcon: Icon(Icons.mail_outline_rounded),
                                ),
                                validator: (v) => (v == null || !v.contains('@')) ? 'Geçerli e-posta gir.' : null,
                              ),
                              const SizedBox(height: 11),
                              TextFormField(
                                controller: _password,
                                obscureText: true,
                                decoration: const InputDecoration(
                                  labelText: 'Şifre',
                                  prefixIcon: Icon(Icons.lock_outline_rounded),
                                ),
                                validator: (v) => _register ? validateNewPassword(v) : (v == null || v.isEmpty ? 'Şifreni gir.' : null),
                              ),
                              if (_register) const Text(
                                'Yeni şifreler bilinen sızıntılara karşı güvenli biçimde kontrol edilir.',
                                style: TextStyle(fontSize: 11, color: AppTheme.muted),
                              ),
                              if (!_register) ...[
                                const SizedBox(height: 6),
                                const Text(
                                  'Kullanım koşulları ve gizlilik bilgilendirmesine aşağıdan ulaşabilirsin.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 10.5, color: AppTheme.muted, height: 1.35),
                                ),
                              ],
                              if (_register) ...[
                                const SizedBox(height: 8),
                                CheckboxListTile(
                                  value: _readPrivacy,
                                  onChanged: _busy
                                      ? null
                                      : (v) => setState(() => _readPrivacy = v ?? false),
                                  controlAffinity: ListTileControlAffinity.leading,
                                  contentPadding: EdgeInsets.zero,
                                  dense: true,
                                  title: const Text(
                                    'KVKK ve gizlilik bilgilendirmesini okudum. Bu, açık rıza değildir.',
                                    style: TextStyle(fontSize: 11.5, color: AppTheme.muted, height: 1.35),
                                  ),
                                ),
                              ],
                              if (_register) ...[
                                TextButton(
                                  onPressed: () => _openLegal(termsOfServiceUrl, 'Kullanım koşulları'),
                                  child: const Text('Kullanım Koşulları'),
                                ),
                                CheckboxListTile(
                                  value: _acceptedTerms,
                                  onChanged: _busy ? null : (v) => setState(() => _acceptedTerms = v ?? false),
                                  controlAffinity: ListTileControlAffinity.leading,
                                  contentPadding: EdgeInsets.zero,
                                  dense: true,
                                  title: const Text('Kullanım koşullarını kabul ediyorum.',
                                    style: TextStyle(fontSize: 11.5, color: AppTheme.muted, height: 1.35)),
                                ),
                              ],
                              if (_error != null) ...[
                                const SizedBox(height: 13),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).colorScheme.error.withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(13),
                                    border: Border.all(
                                      color: Theme.of(context).colorScheme.error.withValues(alpha: 0.25),
                                    ),
                                  ),
                                  child: Text(
                                    _error!,
                                    style: TextStyle(
                                      color: Theme.of(context).colorScheme.error,
                                      fontSize: 11.5,
                                      height: 1.45,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 18),
                              FilledButton(
                                onPressed: _busy ? null : _submit,
                                child: _busy
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.navy),
                                      )
                                    : Text(_register ? 'Hesap oluştur' : 'Giriş yap'),
                              ),
                              const SizedBox(height: 4),
                              TextButton(
                                onPressed: _busy
                                    ? null
                                    : () => setState(() {
                                          _register = !_register;
                                          _readPrivacy = false;
                                          _acceptedTerms = false;
                                          _error = null;
                                        }),
                                child: Text(_register ? 'Zaten hesabın var mı? Giriş yap' : 'Hesabın yok mu? Kayıt ol'),
                              ),
                              if (!_register)
                                Center(
                                  child: TextButton(
                                    onPressed: _busy
                                        ? null
                                        : () async {
                                            final resetEmail = _email.text.trim();
                                            if (resetEmail.isEmpty || !resetEmail.contains('@')) {
                                              setState(() => _error = 'Geçerli bir e-posta adresi yaz.');
                                              return;
                                            }
                                            setState(() {
                                              _busy = true;
                                              _error = null;
                                            });
                                            try {
                                              await ref.read(authRepositoryProvider).resetPassword(resetEmail);
                                              if (mounted) {
                                                setState(() => _error =
                                                    'Şifre sıfırlama isteği alındı. E-posta kutunu kontrol et.');
                                              }
                                            } catch (e) {
                                              if (mounted) setState(() => _error = _friendlyError(e));
                                            } finally {
                                              if (mounted) setState(() => _busy = false);
                                            }
                                          },
                                    child: const Text('Şifremi unuttum'),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 4,
                        children: [
                          TextButton.icon(
                            onPressed: () => _openLegal(privacyPolicyUrl, 'Gizlilik politikası'),
                            icon: const Icon(Icons.policy_outlined, size: 16),
                            label: const Text('Gizlilik Politikası', style: TextStyle(fontSize: 12)),
                          ),
                          TextButton.icon(
                            onPressed: () => _openLegal(termsOfServiceUrl, 'Kullanım koşulları'),
                            icon: const Icon(Icons.description_outlined, size: 16),
                            label: const Text('Kullanım Koşulları', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'H2HFİTNESS  ·  ANTRENMANIN YENİ MERKEZİ',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.muted, fontSize: 9, letterSpacing: 1.2),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
