import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/premium_widgets.dart';
import '../member/member_pricing_screen.dart';
import '../demo/demo_mode_screen.dart';

String? normalizeTurkishMobile(String input) {
  var digits = input.replaceAll(RegExp(r'[\s()+-]'), '');
  if (!RegExp(r'^\d+$').hasMatch(digits)) return null;
  if (digits.startsWith('0090')) digits = digits.substring(4);
  else if (digits.length == 12 && digits.startsWith('90')) digits = digits.substring(2);
  else if (digits.length == 11 && digits.startsWith('0')) digits = digits.substring(1);
  return RegExp(r'^5\d{9}$').hasMatch(digits) ? '+90$digits' : null;
}

class PhoneAuthScreen extends StatefulWidget {
  const PhoneAuthScreen({super.key, this.link = false, this.onEmail});
  final bool link;
  final VoidCallback? onEmail;
  @override
  State<PhoneAuthScreen> createState() => _PhoneAuthScreenState();
}

class _PhoneAuthScreenState extends State<PhoneAuthScreen> {
  final phone = TextEditingController();
  final code = TextEditingController();
  final name = TextEditingController();
  bool register = false, busy = false;
  String? pending, error;
  DateTime? sentAt;
  Timer? timer;
  @override
  void dispose() { timer?.cancel(); phone.dispose(); code.dispose(); name.dispose(); super.dispose(); }
  int get seconds => sentAt == null ? 0 : (60 - DateTime.now().difference(sentAt!).inSeconds).clamp(0, 60).toInt();
  Future<void> send() async {
    if (busy || seconds > 0) return;
    final number = normalizeTurkishMobile(phone.text);
    if (number == null || (register && name.text.trim().length < 2)) {
      setState(() => error = 'Geçerli telefon numarası ve gerekiyorsa ad soyad gir.');
      return;
    }
    setState(() { busy = true; error = null; });
    try {
      final auth = Supabase.instance.client.auth;
      if (widget.link) {
        if (auth.currentUser == null) throw StateError('No session');
        await auth.updateUser(UserAttributes(phone: number));
      } else {
        await auth.signInWithOtp(phone: number, shouldCreateUser: register, data: register ? {'full_name': name.text.trim()} : null);
      }
      if (!mounted) return;
      setState(() { pending = number; sentAt = DateTime.now(); code.clear(); });
      timer?.cancel();
      timer = Timer.periodic(const Duration(seconds: 1), (t) { if (!mounted || seconds == 0) t.cancel(); if (mounted) setState(() {}); });
    } on AuthException catch (e) {
      if (mounted) setState(() => error = e.code == 'over_sms_send_rate_limit' || e.statusCode == '429' ? 'Çok fazla kod istendi. Bir süre bekleyip tekrar dene.' : 'SMS gönderilemedi. Mevcut hesabın varsa e-posta ile giriş yapabilirsin.');
    } catch (_) {
      if (mounted) setState(() => error = 'SMS gönderilemedi. Bağlantını kontrol et veya e-posta ile giriş yap.');
    } finally { if (mounted) setState(() => busy = false); }
  }
  Future<void> verify() async {
    final number = pending;
    if (busy || number == null) return;
    if (!RegExp(r'^\d{6}$').hasMatch(code.text.trim())) { setState(() => error = '6 haneli doğrulama kodunu gir.'); return; }
    setState(() { busy = true; error = null; });
    try {
      final auth = Supabase.instance.client.auth;
      final before = auth.currentUser?.id;
      await auth.verifyOTP(phone: number, token: code.text.trim(), type: widget.link ? OtpType.phoneChange : OtpType.sms);
      if (!mounted) return;
      if (widget.link) {
        if (auth.currentUser?.id != before) throw StateError('Account changed');
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Telefon numaran doğrulandı.')));
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) setState(() => error = 'Kod doğrulanamadı. Süresi dolmuşsa yeni kod iste.');
    } finally { if (mounted) setState(() => busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: widget.link ? AppBar(title: const Text('Telefonla giriş')) : null,
    body: SafeArea(child: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!widget.link) const GymEditorialBanner(title: 'H2H FITNESS', subtitle: 'Telefonla güvenli giriş', imageAsset: 'assets/branding/salon_interior_user.webp', tall: true),
        const SizedBox(height: 20),
        Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Align(alignment: Alignment.centerLeft, child: Icon(Icons.phone_android, size: 24, color: AppTheme.orange)),
          const SizedBox(height: 12),
          Text(widget.link ? 'Hesabına telefon ekle' : register ? 'Telefonla kayıt ol' : 'Telefon numarasıyla giriş', style: const TextStyle(fontSize: 21,fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(widget.link ? 'Numaranı doğrula; mevcut hesabın, rolün ve üyeliğin korunur.' : 'Telefonuna gelen doğrulama koduyla devam et.', style: const TextStyle(color: AppTheme.muted)),
          const SizedBox(height: 18),
          if (register && !widget.link) ...[
            TextField(controller: name, enabled: pending == null && !busy, textCapitalization: TextCapitalization.words, maxLength: 80, decoration: const InputDecoration(labelText: 'Ad soyad', counterText: '')),
            const SizedBox(height: 10),
          ],
          TextField(controller: phone, enabled: pending == null && !busy, keyboardType: TextInputType.phone, autofillHints: const [AutofillHints.telephoneNumber], decoration: const InputDecoration(labelText: 'Telefon numarası', hintText: '05XX XXX XX XX', prefixIcon: Icon(Icons.call))),
          if (pending != null) ...[
            const SizedBox(height: 14),
            TextField(controller: code, enabled: !busy, keyboardType: TextInputType.number, autofillHints: const [AutofillHints.oneTimeCode], inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)], decoration: const InputDecoration(labelText: 'SMS doğrulama kodu')),
          ],
          if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          const SizedBox(height: 16),
          FilledButton(onPressed: busy ? null : pending != null ? verify : seconds > 0 ? null : send, child: Text(busy ? 'Lütfen bekle…' : pending == null ? 'SMS kodu gönder' : 'Kodu doğrula')),
          if (pending != null) ...[
            TextButton(onPressed: busy || seconds > 0 ? null : send, child: Text(seconds > 0 ? 'Tekrar gönder: $seconds sn' : 'Yeni kod gönder')),
            TextButton(onPressed: busy ? null : () => setState(() { pending = null; error = null; code.clear(); }), child: const Text('Numarayı değiştir')),
          ],
          if (!widget.link && pending == null) TextButton(onPressed: busy ? null : () => setState(() { register = !register; error = null; }), child: Text(register ? 'Zaten hesabım var' : 'Yeni hesap oluştur')),
        ]))),
        if (widget.onEmail != null) ...[
          const SizedBox(height: 14),
          OutlinedButton.icon(onPressed: busy ? null : widget.onEmail, icon: const Icon(Icons.mail_outline), label: const Text('E-posta ile giriş', textAlign: TextAlign.center)),
          const SizedBox(height: 8),
          const Text('Mevcut hesabını önce e-posta ile açıp telefon numaranı doğrula. Ayrı hesap oluşturma.', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.muted, fontSize: 12)),
          const SizedBox(height: 16),
          Wrap(alignment: WrapAlignment.center, children: [
            TextButton.icon(onPressed: busy ? null : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MemberPricingScreen())), icon: const Icon(Icons.sell_outlined), label: const Text('Salon fiyatları')),
            TextButton.icon(onPressed: busy ? null : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DemoModeScreen())), icon: const Icon(Icons.play_circle_outline), label: const Text('Demo modu')),
          ]),
        ],
      ])),
    ))),
  );
}

class PhoneLinkButton extends StatelessWidget {
  const PhoneLinkButton({super.key});
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Telefon numaranı doğrula',
    icon: const Icon(Icons.phone_android),
    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PhoneAuthScreen(link: true))),
  );
}
