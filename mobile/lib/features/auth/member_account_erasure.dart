import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/widgets/settled_dialog.dart';

class MemberAccountErasureButton extends StatefulWidget {
  const MemberAccountErasureButton({super.key});

  @override
  State<MemberAccountErasureButton> createState() =>
      _MemberAccountErasureButtonState();
}

class _MemberAccountErasureButtonState extends State<MemberAccountErasureButton> {
  bool _busy = false;

  Future<void> _erase() async {
    if (_busy) return;
    setState(() => _busy = true);
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    try {
      final confirmed = await showSettledDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Hesabımı kalıcı olarak sil'),
          content: const Text(
            'Üye hesabın ve bağlı uygulama kayıtların canlı sistemden silinir. '
            'Yasal olarak saklanması gereken kayıtlar ve yedek kopyalar kendi '
            'saklama sürelerine tabidir. Bu işlem geri alınamaz.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Kalıcı olarak sil'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true || userId == null ||
          client.auth.currentUser?.id != userId) {
        return;
      }
      await client.rpc('delete_my_member_account');
      if (client.auth.currentUser?.id == userId) {
        await client.auth.signOut(scope: SignOutScope.local);
      }
    } on PostgrestException catch (error) {
      if (!mounted) return;
      if (error.code == 'PT428') {
        final signOut = await showSettledDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Yeniden giriş gerekli'),
            content: const Text(
              'Güvenliğin için çıkış yapıp tekrar giriş yaptıktan sonra '
              'hesap silme işlemini yeniden başlat.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Kapat'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Çıkış yap'),
              ),
            ],
          ),
        );
        if (signOut == true && client.auth.currentUser?.id == userId) {
          await client.auth.signOut(scope: SignOutScope.local);
        }
      } else {
        _showFailure();
      }
    } catch (_) {
      if (mounted) _showFailure();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showFailure() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Hesap silme tamamlanamadı. Tekrar dene.')),
    );
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
        onPressed: _busy ? null : _erase,
        icon: const Icon(Icons.delete_outline),
        label: Text(_busy ? 'İşleniyor…' : 'Hesabımı kalıcı olarak sil'),
      );
}
