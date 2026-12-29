import '../../core/widgets/app_motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/legal_links.dart';
import '../../core/theme/app_theme.dart';
import 'auth_providers.dart';
import 'password_security.dart';
import 'google_sign_in.dart';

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
  bool _showPassword = false;
  bool _readPrivacy = false, _acceptedTerms = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (googleSignInLinkFailed.value) {
      _error = 'Google ile giriş tamamlanamadı. Tekrar deneyebilirsin.';
      googleSignInLinkFailed.value = false;
    }
    googleSignInLinkFailed.addListener(_handleGoogleLinkError);
  }

  void _handleGoogleLinkError() {
    if (!googleSignInLinkFailed.value) return;
    setState(() {
      _error = 'Google ile giriş tamamlanamadı. Tekrar deneyebilirsin.';
    });
    googleSignInLinkFailed.value = false;
  }

  @override
  void dispose() {
    googleSignInLinkFailed.removeListener(_handleGoogleLinkError);
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    if (_register && (!_readPrivacy || !_acceptedTerms)) {
      setState(() => _error =
          'Aydınlatmayı okuduğunu belirt ve kullanım koşullarını ayrı olarak kabul et.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final auth = ref.read(authRepositoryProvider);
      if (_register) {
        final confirmed = await auth.signUp(
            fullName: _name.text, email: _email.text, password: _password.text);
        if (mounted && !confirmed) {
          setState(() =>
              _error = 'Kayıt alındı. E-postanı doğrula, ardından giriş yap.');
        }
      } else {
        await auth.signIn(email: _email.text, password: _password.text);
      }
    } catch (e) {
      if (mounted) setState(() => _error = _friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).signInWithGoogle();
    } catch (error) {
      if (!mounted) return;
      final disabled =
          error is AuthException && error.code == 'provider_disabled';
      setState(() => _error = disabled
          ? 'Google ile giriş bu salon için henüz etkinleştirilmedi.'
          : 'Google ile giriş başlatılamadı. Bağlantını kontrol edip tekrar dene.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _friendlyError(Object e) {
    if (e is PasswordSecurityException) return e.message;
    final code = e is AuthException ? e.code : null;
    final message = e is AuthException ? e.message.toLowerCase() : '';
    if (code == 'invalid_credentials' ||
        message.contains('invalid login credentials')) {
      return 'E-posta veya şifre hatalı.';
    }
    if (code == 'email_not_confirmed') {
      return 'Giriş yapmadan önce e-postandaki doğrulama bağlantısını aç.';
    }
    if (code == 'user_already_exists' ||
        message.contains('user already registered')) {
      return 'Bu e-posta zaten kayıtlı.';
    }
    if (code == 'weak_password' || message.contains('password should be')) {
      return 'Daha güçlü bir şifre seçip tekrar dene.';
    }
    if (code == 'email_address_not_authorized' ||
        message.contains('email address not authorized')) {
      return 'Supabase deneme e-posta servisi bu adresi kabul etmiyor. Şimdilik yalnızca proje ekibindeki doğrulanmış adreslere e-posta gönderebiliyor.';
    }
    if (code == 'over_email_send_rate_limit' ||
        code == 'over_request_rate_limit' ||
        message.contains('email rate limit')) {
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

  Future<void> _resetPassword() async {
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
  }

  static const _headingStyle = TextStyle(
    color: AppTheme.accent,
    fontFamily: 'BarlowCondensed',
    fontSize: 42,
    fontWeight: FontWeight.w800,
    height: 1.04,
  );

  static const _labelStyle = TextStyle(
    color: AppTheme.ink,
    fontWeight: FontWeight.w700,
    fontSize: 14,
  );

  Future<void> _openLegal(String url) async {
    try {
      if (await launchUrl(Uri.parse(url),
          mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {
      // An unavailable browser must not change the form state.
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bağlantı açılamadı. Tekrar dene.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppTheme.accentSoft,
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: CustomScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 46, 24, 42),
                      child: Column(
                        children: [
                          SvgPicture.asset(
                            'assets/branding/gym_logo.svg',
                            width: 76,
                            height: 76,
                            excludeFromSemantics: true,
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'H2H FITNESS',
                            style: _headingStyle,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'En iyisinin bir iyisi',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppTheme.accent,
                              fontFamily: 'Outfit',
                              fontSize: 19,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        color: AppTheme.panel,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(32),
                        ),
                      ),
                      child: SafeArea(
                        top: false,
                        minimum: const EdgeInsets.fromLTRB(24, 26, 24, 20),
                        child: Form(
                          key: _formKey,
                          child: AutofillGroup(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  _register ? 'Üye kaydı' : 'Hoş geldin',
                                  style: _headingStyle,
                                ),
                                const SizedBox(height: 18),
                                if (_register) ...[
                                  const Text(
                                    'Ad soyad ve e-posta, hesabını oluşturmak ve '
                                    'doğrulamak için kullanılır. Sağlık ve pazarlama '
                                    'izinleri kayıt için zorunlu değildir.',
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        _openLegal(privacyPolicyUrl),
                                    child: const Text(
                                        'KVKK ve gizlilik bilgilendirmesi'),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text('Ad soyad', style: _labelStyle),
                                  const SizedBox(height: 6),
                                  TextFormField(
                                    controller: _name,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    textInputAction: TextInputAction.next,
                                    autofillHints: const [AutofillHints.name],
                                    decoration: const InputDecoration(
                                      hintText: 'Adın ve soyadın',
                                    ),
                                    validator: (value) => (value == null ||
                                            value.trim().length < 2)
                                        ? 'Ad soyad gir.'
                                        : null,
                                  ),
                                  const SizedBox(height: 16),
                                ],
                                const Text('E-posta', style: _labelStyle),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: _email,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  autofillHints: [
                                    _register
                                        ? AutofillHints.email
                                        : AutofillHints.username,
                                  ],
                                  decoration: const InputDecoration(
                                    hintText: 'ornek@eposta.com',
                                  ),
                                  validator: (value) =>
                                      (value == null || !value.contains('@'))
                                          ? 'Geçerli e-posta gir.'
                                          : null,
                                ),
                                const SizedBox(height: 16),
                                const Text('Şifre', style: _labelStyle),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: _password,
                                  obscureText: !_showPassword,
                                  textInputAction: TextInputAction.done,
                                  autofillHints: [
                                    _register
                                        ? AutofillHints.newPassword
                                        : AutofillHints.password,
                                  ],
                                  decoration: InputDecoration(
                                    hintText: 'Şifreni gir',
                                    suffixIcon: IconButton(
                                      tooltip: _showPassword
                                          ? 'Şifreyi gizle'
                                          : 'Şifreyi göster',
                                      icon: MotionIcon(_showPassword
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined),
                                      onPressed: () => setState(() {
                                        _showPassword = !_showPassword;
                                      }),
                                    ),
                                  ),
                                  validator: (value) => _register
                                      ? validateNewPassword(value)
                                      : (value?.isNotEmpty == true
                                          ? null
                                          : 'Şifreni gir.'),
                                  onFieldSubmitted: (_) {
                                    if (!_busy) _submit();
                                  },
                                ),
                                if (!_register)
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton(
                                      onPressed: _busy ? null : _resetPassword,
                                      style: TextButton.styleFrom(
                                        padding: EdgeInsets.zero,
                                      ),
                                      child: const Text('Şifremi unuttum'),
                                    ),
                                  ),
                                if (_register)
                                  Material(
                                    type: MaterialType.transparency,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        CheckboxListTile(
                                          contentPadding: EdgeInsets.zero,
                                          controlAffinity:
                                              ListTileControlAffinity.leading,
                                          value: _readPrivacy,
                                          onChanged: _busy
                                              ? null
                                              : (value) => setState(() =>
                                                  _readPrivacy =
                                                      value ?? false),
                                          title: const Text(
                                              'KVKK ve gizlilik bilgilendirmesini okudum.'),
                                        ),
                                        TextButton(
                                          onPressed: () =>
                                              _openLegal(termsOfServiceUrl),
                                          child:
                                              const Text('Kullanım koşulları'),
                                        ),
                                        CheckboxListTile(
                                          contentPadding: EdgeInsets.zero,
                                          controlAffinity:
                                              ListTileControlAffinity.leading,
                                          value: _acceptedTerms,
                                          onChanged: _busy
                                              ? null
                                              : (value) => setState(() =>
                                                  _acceptedTerms =
                                                      value ?? false),
                                          title: const Text(
                                              'Kullanım koşullarını kabul ediyorum.'),
                                        ),
                                      ],
                                    ),
                                  ),
                                if (_error case final error?)
                                  Padding(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 8),
                                    child: MotionError(
                                      key: ValueKey(error),
                                      enabled: !error
                                              .startsWith('Kayıt alındı') &&
                                          !error.startsWith(
                                              'Şifre sıfırlama isteği alındı'),
                                      child: Semantics(
                                        liveRegion: true,
                                        child: Text(
                                          error,
                                          style: TextStyle(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .error,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                SizedBox(height: _register ? 18 : 6),
                                FilledButton(
                                  onPressed: _busy ? null : _submit,
                                  child: _busy
                                      ? const SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppTheme.onAccent,
                                          ),
                                        )
                                      : Text(_register
                                          ? 'Hesap oluştur'
                                          : 'Giriş yap'),
                                ),
                                if (supportsGoogleSignIn) ...[
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 12),
                                    child: Row(
                                      children: [
                                        Expanded(child: Divider()),
                                        Padding(
                                          padding: EdgeInsets.symmetric(
                                              horizontal: 12),
                                          child: Text('veya'),
                                        ),
                                        Expanded(child: Divider()),
                                      ],
                                    ),
                                  ),
                                  OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(0, 50),
                                      side: const BorderSide(
                                          color: AppTheme.controlBorder),
                                    ),
                                    onPressed: _busy ? null : _signInWithGoogle,
                                    child: const Text('Google ile devam et'),
                                  ),
                                ],
                                if (!_register)
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    children: [
                                      TextButton(
                                        onPressed: () =>
                                            _openLegal(privacyPolicyUrl),
                                        child: const Text('KVKK ve gizlilik'),
                                      ),
                                      TextButton(
                                        onPressed: () =>
                                            _openLegal(termsOfServiceUrl),
                                        child: const Text('Kullanım koşulları'),
                                      ),
                                    ],
                                  ),
                                const SizedBox(height: 8),
                                TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () => setState(() {
                                            _register = !_register;
                                            _showPassword = false;
                                            _readPrivacy = false;
                                            _acceptedTerms = false;
                                            _error = null;
                                          }),
                                  child: Text.rich(
                                    TextSpan(
                                      style:
                                          const TextStyle(color: AppTheme.ink),
                                      children: [
                                        TextSpan(
                                          text: _register
                                              ? 'Zaten hesabın var mı? '
                                              : 'Hesabın yok mu? ',
                                        ),
                                        TextSpan(
                                          text: _register
                                              ? 'Giriş yap'
                                              : 'Kayıt ol',
                                          style: const TextStyle(
                                            color: AppTheme.accent,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: ColoredBox(color: AppTheme.panel),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
