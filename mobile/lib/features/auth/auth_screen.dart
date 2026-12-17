import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/access/role_access.dart';
import 'auth_providers.dart';
import '../member/member_sport_features_screen.dart';
import '../member/member_pricing_screen.dart';
import '../demo/demo_mode_screen.dart';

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
  final _gymName = TextEditingController();
  final _gymAddress = TextEditingController();
  final _gymPhone = TextEditingController();
  final _registrationNumber = TextEditingController();
  bool _register = false, _busy = false, _ownerApply = false;
  bool _staffLogin = false;
  String? _error;
  bool _noticeIsSuccess = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _gymName.dispose();
    _gymAddress.dispose();
    _gymPhone.dispose();
    _registrationNumber.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _busy = true; _error = null; _noticeIsSuccess = false; });
    try {
      final auth = ref.read(authRepositoryProvider);
      if (_ownerApply) {
        await Supabase.instance.client.rpc('submit_owner_application', params: {
          'applicant_name': _name.text.trim(),
          'applicant_email': _email.text.trim().toLowerCase(),
          'requested_gym_name': _gymName.text.trim(),
          'requested_gym_address': _gymAddress.text.trim(),
          'requested_gym_phone': _gymPhone.text.trim(),
          'registration_number': _registrationNumber.text.trim(),
        });
        if (mounted) setState(() {
          _error = 'Başvurun alındı. İnceleme sürecinde aynı e-posta ile normal hesap oluşturup e-postanı doğrula. Onaydan sonra salon sahibi yetkin açılacak.';
          _noticeIsSuccess = true;
          _ownerApply = false;
        });
      } else if (_register) {
        final confirmed = await auth.signUp(fullName: _name.text, email: _email.text, password: _password.text);
        if (mounted && !confirmed) {
          setState(() {
            _register = false;
            _password.clear();
            _error = 'Hesabın oluşturuldu. E-postanı doğrula; ardından giriş yapabilirsin.';
            _noticeIsSuccess = true;
          });
        }
      } else {
        await auth.signIn(email: _email.text, password: _password.text);
        try {
          final profile = await Supabase.instance.client.from('profiles')
              .select('role').eq('id', Supabase.instance.client.auth.currentUser!.id).maybeSingle();
          final actualRole = profile?['role'] as String?;
          if (!isSupportedAppRole(actualRole)) {
            throw StateError('Hesap yetkisi doğrulanamadı. Salon yöneticisiyle iletişime geç.');
          }
          final isStaffRole = isStaffAppRole(actualRole);
          if (_staffLogin != isStaffRole) {
            throw StateError('Giriş türü hesap yetkinle eşleşmiyor. Doğru giriş ekranını kullan.');
          }
        } catch (_) {
          await auth.signOut();
          rethrow;
        }
      }
    } catch (e) {
      if (mounted) setState(() { _error = _friendlyError(e); _noticeIsSuccess = false; });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _friendlyError(Object e) {
    final s = e.toString().toLowerCase();
    if (s.contains('giriş türü hesap yetkinle eşleşmiyor')) return 'Bu hesap bu giriş türüne yetkili değil. Üye veya Personel Girişi ekranını doğru seç.';
    if (s.contains('pgrst202') || s.contains('could not find the function') || s.contains('submit_owner_application')) {
      return 'Salon başvuru servisi henüz etkin değil. Uygulamayı güncelle ve tekrar dene.';
    }
    if (s.contains('bu salon için zaten onaylanmış bir yönetici') ||
        s.contains('a salon owner is already configured')) {
      return 'H2HFITNESS tek salon üzerinden çalışır ve yönetici hesabı zaten kayıtlı. İkinci salon başvurusu kabul edilmiyor; mevcut yönetici hesabıyla giriş yap.';
    }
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
          colors: [Color(0xFF292929), AppTheme.navy, Color(0xFF000000)],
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
                        color: const Color(0xFFF7F7F7),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFFFFFFF), width: 3),
                        boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 30, spreadRadius: 1, offset: Offset(0, 10))],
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
                      border: Border.all(color: AppTheme.surfaceBorder),
                      boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 28, offset: Offset(0, 12))],
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text(_ownerApply ? 'Salon sahibi başvurusu' : _register ? 'Aramıza katıl' : 'Tekrar hoş geldin',
                          style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        Text(_ownerApply ? 'H2H FITNESS salonunun yönetimini üstlenmek için başvurunu gönder.' : _register ? 'Hesabını oluştur ve spor yolculuğuna başla.' : 'Hesabına giriş yap ve kaldığın yerden devam et.',
                          style: const TextStyle(color: AppTheme.muted, height: 1.4)),
                        const SizedBox(height: 18),
                        if (!_register && !_ownerApply) ...[
                          SegmentedButton<bool>(
                            segments: const [
                              ButtonSegment(value: false, icon: Icon(Icons.person_outline), label: Text('Üye Girişi')),
                              ButtonSegment(value: true, icon: Icon(Icons.badge_outlined), label: Text('Personel Girişi')),
                            ],
                            selected: {_staffLogin},
                            onSelectionChanged: _busy ? null : (values) => setState(() {
                              _staffLogin = values.first;
                              _error = null;
                            }),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _staffLogin
                              ? 'Personel hesabı salon sahibi tarafından yetkilendirilmiş olmalıdır.'
                              : 'Üye hesabınla giriş yap veya yeni üyelik oluştur.',
                            style: const TextStyle(color: AppTheme.muted, fontSize: 11),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (_register || _ownerApply) ...[
                          TextFormField(controller: _name, textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(labelText: 'Ad soyad', prefixIcon: Icon(Icons.person_outline)),
                            validator: (v) => (v == null || v.trim().length < 2) ? 'Ad soyad gir.' : null),
                          const SizedBox(height: 13),
                        ],
                        TextFormField(controller: _email, keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(labelText: 'E-posta', prefixIcon: Icon(Icons.mail_outline)),
                          validator: (v) => (v == null || !v.contains('@')) ? 'Geçerli e-posta gir.' : null),
                        if (_ownerApply) ...[
                          const SizedBox(height: 13),
                          TextFormField(controller: _gymName,
                            decoration: const InputDecoration(labelText: 'Salonun adı', prefixIcon: Icon(Icons.fitness_center)),
                            validator: (v) => (v == null || v.trim().length < 2) ? 'Salon adını gir.' : null),
                          const SizedBox(height: 13),
                          TextFormField(controller: _gymAddress, maxLines: 2,
                            decoration: const InputDecoration(labelText: 'Salonun açık adresi', prefixIcon: Icon(Icons.location_on_outlined)),
                            validator: (v) => (v == null || v.trim().length < 8) ? 'Açık adresi gir.' : null),
                          const SizedBox(height: 13),
                          TextFormField(controller: _gymPhone, keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(labelText: 'Salon telefonu', prefixIcon: Icon(Icons.phone_outlined)),
                            validator: (v) => (v == null || v.trim().length < 7) ? 'Salon telefonunu gir.' : null),
                          const SizedBox(height: 13),
                          TextFormField(controller: _registrationNumber,
                            decoration: const InputDecoration(labelText: 'Vergi / işletme kayıt numarası (isteğe bağlı)', prefixIcon: Icon(Icons.assignment_outlined))),
                          const SizedBox(height: 8),
                          const Text('Başvuru onaylanmadan hiçbir hesaba salon sahibi yetkisi verilmez.', style: TextStyle(color: AppTheme.muted, fontSize: 11)),
                        ] else ...[
                          const SizedBox(height: 13),
                          TextFormField(controller: _password, obscureText: true,
                            decoration: const InputDecoration(labelText: 'Şifre', prefixIcon: Icon(Icons.lock_outline)),
                            validator: (v) => (v == null || v.length < 8) ? 'Şifre en az 8 karakter olmalı.' : null),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _noticeIsSuccess
                                  ? const Color(0xFF173B2C)
                                  : const Color(0xFF3B2925),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _noticeIsSuccess
                                    ? const Color(0xFF397A59)
                                    : const Color(0xFF795044),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  _noticeIsSuccess ? Icons.check_circle : Icons.info_outline,
                                  color: _noticeIsSuccess
                                      ? const Color(0xFF8BD5A8)
                                      : const Color(0xFFE0B39D),
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(child: Text(
                                  _error!,
                                  style: TextStyle(
                                    color: _noticeIsSuccess
                                        ? const Color(0xFFD4F0DF)
                                        : const Color(0xFFF0D8CF),
                                    height: 1.35,
                                  ),
                                )),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: _busy ? null : _submit,
                          child: _busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.navy))
                            : Text(_ownerApply ? 'BAŞVURU GÖNDER' : _register ? 'HESAP OLUŞTUR' : 'GİRİŞ YAP'),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _busy || _staffLogin || _ownerApply ? null : () => setState(() { _register = !_register; _error = null; }),
                          child: Text(_register ? 'Zaten hesabın var mı? Giriş yap' : (_staffLogin ? 'Personel hesapları salon sahibi tarafından açılır' : 'Hesabın yok mu? Kayıt ol')),
                        ),
                        if (!_register && !_ownerApply)
                          Center(child: TextButton(
                            onPressed: _busy ? null : () async {
                              if (_email.text.trim().isEmpty) { setState(() => _error = 'Önce e-posta adresini yaz.'); return; }
                              setState(() { _busy = true; _error = null; });
                              try {
                                await ref.read(authRepositoryProvider).resetPassword(_email.text);
                                if (mounted) setState(() { _error = 'Şifre sıfırlama isteği alındı. E-posta kutunu kontrol et.'; _noticeIsSuccess = true; });
                              } catch (e) {
                                if (mounted) setState(() { _error = _friendlyError(e); _noticeIsSuccess = false; });
                              } finally {
                                if (mounted) setState(() => _busy = false);
                              }
                            },
                            child: const Text('Şifremi unuttum'),
                          )),
                        if (!_register && !_ownerApply && !_staffLogin)
                          Center(child: TextButton.icon(
                            onPressed: _busy ? null : () => setState(() {
                              _ownerApply = true;
                              _error = null;
                            }),
                            icon: const Icon(Icons.storefront_outlined),
                            label: const Text('Salon sahibi başvurusu yap'),
                          )),
                        if (_ownerApply)
                          Center(child: TextButton(
                            onPressed: _busy ? null : () => setState(() {
                              _ownerApply = false;
                              _error = null;
                            }),
                            child: const Text('Giriş ekranına dön'),
                          )),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 18),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const DemoModeScreen()),
                    ),
                    icon: const Icon(Icons.play_circle_outline),
                    label: const Text('DEMO MODUNU DENE'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.white,
                      side: const BorderSide(color: AppTheme.surfaceBorder),
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      textStyle: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: .7),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text('HESAP AÇMADAN KEŞFET',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.lime, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.4)),
                  const SizedBox(height: 6),
                  Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
                    TextButton.icon(
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MemberPricingScreen())),
                      icon: const Icon(Icons.sell_outlined),
                      label: const Text('Salon fiyatları'),
                    ),
                    TextButton.icon(
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MovementLibraryScreen())),
                      icon: const Icon(Icons.accessibility_new),
                      label: const Text('Hareket kütüphanesi'),
                    ),
                    TextButton.icon(
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DailyTipsScreen())),
                      icon: const Icon(Icons.lightbulb_outline),
                      label: const Text('Günlük öneriler'),
                    ),
                  ]),
                  const SizedBox(height: 10),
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


