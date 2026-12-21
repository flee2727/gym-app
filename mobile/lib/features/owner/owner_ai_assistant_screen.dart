import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/function_error.dart';
import '../../core/widgets/settled_dialog.dart';

class OwnerAiAssistantScreen extends StatefulWidget {
  const OwnerAiAssistantScreen({super.key, this.reply});

  final Future<String> Function(String message)? reply;

  @override
  State<OwnerAiAssistantScreen> createState() => _OwnerAiAssistantScreenState();
}

class _OwnerAiAssistantScreenState extends State<OwnerAiAssistantScreen> {
  final _message = TextEditingController();
  final _chatScroll = ScrollController();
  final List<Map<String, String>> _conversation = [];
  bool _busy = false;
  String? _error;
  bool? _aiAccepted;
  bool _permissionLoading = false;
  bool _granting = false;
  String? _permissionError;

  @override
  void initState() {
    super.initState();
    if (widget.reply == null) _loadAiPermission();
  }

  Future<void> _loadAiPermission() async {
    setState(() {
      _permissionLoading = true;
      _permissionError = null;
    });
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) throw StateError('Oturum gerekli.');
      final row = await Supabase.instance.client
          .from('ai_transfer_permissions')
          .select('accepted')
          .eq('user_id', uid)
          .eq('notice_version', 'v1')
          .maybeSingle();
      if (mounted) setState(() => _aiAccepted = row?['accepted'] == true);
    } catch (_) {
      if (mounted) setState(() => _permissionError = 'AI izin durumu alınamadı.');
    } finally {
      if (mounted) setState(() => _permissionLoading = false);
    }
  }

  Future<void> _grantAiPermission() async {
    final confirmed = await showSettledDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('AI veri aktarım izni'),
        content: const Text(
          'Salon operasyon verileri (dersler, vardiyalar, müsaitlik, doluluk ve randevu sayıları) yurt dışındaki yapay zekâ sağlayıcısına (Groq) aktarılabilir. Üye adı, telefonu ve sağlık verisi gönderilmez. İzin isteğe bağlıdır; dilediğiniz zaman geri çekebilirsiniz.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Kapat')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('İzin ver')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _granting = true);
    try {
      await Supabase.instance.client.rpc(
        'set_ai_transfer_permission',
        params: {'p_accepted': true, 'p_version': 'v1'},
      );
      if (mounted) {
        setState(() => _aiAccepted = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('AI aktarım izni verildi.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('AI aktarım izni verilemedi.')),
        );
      }
    } finally {
      if (mounted) setState(() => _granting = false);
    }
  }

  Widget _permissionScaffold(Widget child) => Scaffold(
        appBar: AppBar(
          title: const Row(children: [
            Icon(Icons.auto_awesome, color: AppTheme.lime),
            SizedBox(width: 8),
            Expanded(child: Text('H2H YÖNETİM AI', maxLines: 1, overflow: TextOverflow.ellipsis)),
          ]),
        ),
        body: child,
      );

  Widget _permissionGate() => _permissionScaffold(
        ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppTheme.panel,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppTheme.lime.withValues(alpha: .3)),
              ),
              child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.privacy_tip_outlined, color: AppTheme.lime, size: 28),
                SizedBox(height: 10),
                Text('AI asistanı için izin gerekli', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
                SizedBox(height: 6),
                Text(
                  'Yönetim asistanı, salon operasyon verilerini yurt dışındaki Groq hizmetine gönderebilir. Üye adı, telefonu ve sağlık verisi gönderilmez. İzin vermemeniz temel hizmetleri etkilemez.',
                  style: TextStyle(color: Colors.white70, height: 1.4, fontSize: 12),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _granting ? null : _grantAiPermission,
              child: Text(_granting ? 'Kaydediliyor…' : 'AI aktarım izni ver'),
            ),
            TextButton(onPressed: _loadAiPermission, child: const Text('Tekrar kontrol et')),
          ],
        ),
      );

  @override
  void dispose() {
    _message.dispose();
    _chatScroll.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _chatScroll.hasClients) {
        _chatScroll.jumpTo(_chatScroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _ask([String? suggested]) async {
    final prompt = (suggested ?? _message.text).trim();
    if (prompt.isEmpty || prompt.length > 1200) {
      setState(() => _error = 'Mesajını yaz (en fazla 1200 karakter).');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _conversation.add({'role': 'user', 'text': prompt});
      _message.clear();
    });
    _scrollToBottom();
    try {
      final String answer;
      if (widget.reply != null) {
        answer = await widget.reply!(prompt);
      } else {
        final response = await Supabase.instance.client.functions.invoke(
          'owner-assistant', body: {'message': prompt},
        );
        final data = response.data;
        if (response.status != 200 || data is! Map || data['answer'] is! String) {
          throw StateError(data is Map
              ? (data['error']?.toString() ?? 'Asistan şu anda kullanılamıyor.')
              : 'Asistan şu anda kullanılamıyor.');
        }
        answer = data['answer'] as String;
      }
      if (mounted) {
        setState(() => _conversation.add({
          'role': 'assistant',
          'text': answer,
        }));
        _scrollToBottom();
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = error is StateError
            ? error.message.toString()
            : functionErrorMessage(
                error,
                fallback:
                    'Yönetim asistanı şu anda kullanılamıyor. Ücretsiz AI yapılandırmasını kontrol edin.',
              ));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.reply == null) {
      if (_permissionLoading) {
        return _permissionScaffold(const Center(child: CircularProgressIndicator()));
      }
      if (_permissionError != null) {
        return _permissionScaffold(Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_permissionError!),
            const SizedBox(height: 12),
            TextButton(onPressed: _loadAiPermission, child: const Text('Tekrar dene')),
          ]),
        ));
      }
      if (_aiAccepted != true) return _permissionGate();
    }
    return Scaffold(
      appBar: AppBar(
      title: const Row(children: [
        Icon(Icons.auto_awesome, color: AppTheme.lime),
        SizedBox(width: 8),
        Expanded(child: Text('H2H YÖNETİM AI', maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]),
    ),
    body: Column(children: [
      Expanded(
        child: ListView(
          controller: _chatScroll,
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF29445A), Color(0xFF111D2C)],
                ),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppTheme.lime.withValues(alpha: .3)),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.insights, color: AppTheme.lime, size: 28),
                  SizedBox(height: 10),
                  Text(
                    'Salon operasyonlarını tek yerden değerlendir.',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Bugünkü dersler, kapasite, katılım, PT randevuları, personel vardiyaları ve aktif üyelikler hakkında soru sor.',
                    style: TextStyle(color: Colors.white70, height: 1.4, fontSize: 12),
                  ),
                ],
              ),
            ),
            if (_conversation.isEmpty) ...[
              const SizedBox(height: 18),
              const Text(
                'HIZLI SORULAR',
                style: TextStyle(
                  color: AppTheme.lime,
                  fontWeight: FontWeight.w900,
                  fontSize: 11,
                  letterSpacing: 1.2,
                ),
              ),
              ...[
                'Bugünkü grup derslerini ve doluluklarını özetle.',
                'Bugün personel vardiya durumumuz nasıl?',
                'PT randevularında bekleyen ve tamamlanan kaç kayıt var?',
                'Şu an salon doluluğu ve aktif üyelik durumu nedir?',
              ].map((question) => Align(
                alignment: Alignment.centerLeft,
                child: ActionChip(
                  avatar: const Icon(Icons.chat_bubble_outline, size: 16),
                  label: Text(question),
                  onPressed: _busy ? null : () => _ask(question),
                ),
              )),
            ],
            ..._conversation.map((message) => Align(
              alignment: message['role'] == 'user'
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * .84,
                ),
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: message['role'] == 'user'
                      ? AppTheme.accentSoft
                      : AppTheme.panel,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppTheme.surfaceBorder),
                ),
                child: Text(
                  message['text'] ?? '',
                  style: const TextStyle(height: 1.45),
                ),
              ),
            )),
            if (_busy)
              const Padding(
                padding: EdgeInsets.all(14),
                child: Row(children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 10),
                  Text(
                    'Operasyon verileri değerlendiriliyor…',
                    style: TextStyle(color: AppTheme.muted),
                  ),
                ]),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _error!,
                  style: const TextStyle(color: AppTheme.danger),
                ),
              ),
            const SizedBox(height: 12),
            const Text(
              'Asistan yalnızca toplu operasyon verilerini görür. Üye adları, telefonlar ve özel sağlık bilgileri AI sağlayıcısına gönderilmez. Asistan değişiklik yapmaz; işlemleri yönetim ekranından sen onaylarsın.',
              style: TextStyle(
                color: AppTheme.muted,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _message,
                  maxLength: 1200,
                  minLines: 1,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    hintText: 'Yönetim asistanına sor…',
                    counterText: '',
                  ),
                  onSubmitted: _busy ? null : (_) => _ask(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: _busy ? null : () => _ask(),
                icon: const Icon(Icons.send_rounded),
                tooltip: 'Gönder',
              ),
            ],
          ),
        ),
      ),
    ]),
    );
  }
}
