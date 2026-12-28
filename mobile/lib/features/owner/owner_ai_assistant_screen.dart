import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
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
      if (mounted) {
        setState(() => _permissionError = 'AI izin durumu alınamadı.');
      }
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
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Kapat')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('İzin ver')),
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

  static const _privacyDetails =
      'Asistan, salonun operasyon bilgilerini özetler. Üye adları, telefonlar '
      've sağlık kayıtları salon verilerinden aktarılmaz. Soruna kişisel bilgi '
      'yazma. Asistan değişiklik yapmaz.';

  void _showPrivacy() {
    showSettledDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Gizlilik ve güvenlik'),
        content: const Text(_privacyDetails),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Kapat'),
          ),
        ],
      ),
    );
  }

  AppBar _header({bool active = false}) => AppBar(
        titleSpacing: 14,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppTheme.accent,
                borderRadius: BorderRadius.circular(7),
              ),
              child: const Icon(Icons.auto_awesome_rounded,
                  color: AppTheme.onAccent, size: 16),
            ),
            const SizedBox(width: 8),
            const Flexible(
              child: Text('H2H YÖNETİM AI',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        actions: [
          if (active)
            const Padding(
              padding: EdgeInsets.only(right: 2),
              child: _AssistantPill('Aktif'),
            ),
          IconButton(
            tooltip: 'Asistan gizliliği',
            onPressed: _showPrivacy,
            icon: const Icon(Icons.info_outline_rounded),
          ),
          const SizedBox(width: 4),
        ],
      );

  Widget _permissionScaffold(Widget child) => Scaffold(
        appBar: _header(),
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
              child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.privacy_tip_outlined,
                        color: AppTheme.lime, size: 28),
                    SizedBox(height: 10),
                    Text('AI asistanı için izin gerekli',
                        style: TextStyle(
                            fontSize: 19, fontWeight: FontWeight.w900)),
                    SizedBox(height: 6),
                    Text(
                      'Yönetim asistanı, salon operasyon verilerini yurt dışındaki Groq hizmetine gönderebilir. Üye adı, telefonu ve sağlık verisi gönderilmez. İzin vermemeniz temel hizmetleri etkilemez.',
                      style: TextStyle(
                          color: AppTheme.muted, height: 1.4, fontSize: 12),
                    ),
                  ]),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _granting ? null : _grantAiPermission,
              child: Text(_granting ? 'Kaydediliyor…' : 'AI aktarım izni ver'),
            ),
            TextButton(
                onPressed: _loadAiPermission,
                child: const Text('Tekrar kontrol et')),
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
    if (_busy) return;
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
          'owner-assistant',
          body: {'message': prompt},
        );
        final data = response.data;
        if (response.status != 200 ||
            data is! Map ||
            data['answer'] is! String) {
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
            : 'Yönetim asistanı şu anda kullanılamıyor. Ücretsiz AI yapılandırmasını kontrol edin.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static const _questions = [
    ('Ders ve doluluk', 'Bugünkü grup derslerini ve doluluklarını özetle.'),
    ('Personel', 'Bugün personel vardiya durumumuz nasıl?'),
    ('PT seansları', 'PT randevularında bekleyen ve tamamlanan kaç kayıt var?'),
    ('Doluluk ve üyelik', 'Şu an salon doluluğu ve aktif üyelik durumu nedir?'),
  ];

  @override
  Widget build(BuildContext context) {
    if (widget.reply == null) {
      if (_permissionLoading) {
        return _permissionScaffold(
            const Center(child: LinearProgressIndicator()));
      }
      if (_permissionError != null) {
        return _permissionScaffold(Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_permissionError!),
            const SizedBox(height: 12),
            TextButton(
                onPressed: _loadAiPermission, child: const Text('Tekrar dene')),
          ]),
        ));
      }
      if (_aiAccepted != true) return _permissionGate();
    }

    return Scaffold(
      appBar: _header(active: true),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _chatScroll,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              children: [
                if (_conversation.isEmpty) ...[
                  const _AssistantOverview(),
                  const SizedBox(height: 18),
                  const Row(children: [
                    Icon(Icons.monitor_heart_outlined,
                        color: AppTheme.accent, size: 18),
                    SizedBox(width: 6),
                    Text('HIZLI SORULAR',
                        style: TextStyle(
                            color: AppTheme.accent,
                            fontWeight: FontWeight.w800)),
                  ]),
                  const SizedBox(height: 10),
                  for (var index = 0; index < _questions.length; index += 2)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var column = 0; column < 2; column++) ...[
                              if (column != 0) const SizedBox(width: 10),
                              Expanded(
                                child: _QuestionCard(
                                  category: _questions[index + column].$1,
                                  prompt: _questions[index + column].$2,
                                  onPressed: () =>
                                      _ask(_questions[index + column].$2),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 4),
                  _AssistantPanel(
                    color: AppTheme.panelRaised,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Icon(Icons.lock_outline_rounded,
                              size: 17, color: AppTheme.accent),
                          const SizedBox(width: 6),
                          const Expanded(
                            child: Text('Gizlilik ve güvenlik',
                                style: TextStyle(fontWeight: FontWeight.w800)),
                          ),
                          IconButton(
                            tooltip: 'Gizlilik ayrıntıları',
                            onPressed: _showPrivacy,
                            icon: const Icon(Icons.info_outline_rounded,
                                size: 17),
                          ),
                        ]),
                        const Text(_privacyDetails,
                            style: TextStyle(
                                color: AppTheme.muted,
                                height: 1.4,
                                fontSize: 12)),
                      ],
                    ),
                  ),
                ],
                for (final message in _conversation)
                  Align(
                    alignment: message['role'] == 'user'
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: .9,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _AssistantPanel(
                          color: message['role'] == 'user'
                              ? AppTheme.accentSoft
                              : AppTheme.panel,
                          child: Text(message['text'] ?? '',
                              style: const TextStyle(height: 1.45)),
                        ),
                      ),
                    ),
                  ),
                if (_busy)
                  const _AssistantPanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Operasyon verileri değerlendiriliyor…',
                            style: TextStyle(color: AppTheme.muted)),
                        SizedBox(height: 8),
                        LinearProgressIndicator(minHeight: 2),
                      ],
                    ),
                  ),
                if (_error case final error?)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(error,
                        style: const TextStyle(color: AppTheme.danger)),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(14, 4, 14, 10),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppTheme.panel,
                border: Border.all(color: AppTheme.line),
                borderRadius: BorderRadius.circular(28),
                boxShadow: const [
                  BoxShadow(
                      color: Color(0x20530506),
                      blurRadius: 12,
                      offset: Offset(0, 4)),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(12, 0, 6, 13),
                    child: Icon(Icons.auto_awesome_outlined,
                        size: 20, color: AppTheme.accent),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _message,
                      maxLength: 1200,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        hintText: 'Yönetim asistanına sor…',
                        counterText: '',
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(vertical: 13),
                      ),
                      onSubmitted: _busy ? null : (_) => _ask(),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 2, 4, 2),
                    child: IconButton.filled(
                      onPressed: _busy ? null : () => _ask(),
                      icon: const Icon(Icons.send_rounded),
                      tooltip: 'Gönder',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AssistantOverview extends StatelessWidget {
  const _AssistantOverview();

  @override
  Widget build(BuildContext context) => const _AssistantPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: AppTheme.accent,
                  foregroundColor: AppTheme.onAccent,
                  child: Icon(Icons.insights_rounded),
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Align(
                    alignment: Alignment.topRight,
                    child: _AssistantPill('Yönetim Asistanı'),
                  ),
                ),
              ],
            ),
            SizedBox(height: 14),
            Text('Salon operasyonlarını tek yerden değerlendir.',
                style: TextStyle(
                    color: AppTheme.accent,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    height: 1.16)),
            SizedBox(height: 8),
            Text(
              'Bugünkü dersler, kapasite, katılım, PT randevuları, personel vardiyaları ve aktif üyelikler hakkında soru sor.',
              style:
                  TextStyle(color: AppTheme.muted, height: 1.45, fontSize: 13),
            ),
            SizedBox(height: 12),
            Wrap(
              spacing: 4,
              runSpacing: 5,
              children: [
                _AssistantPill('Dersler'),
                _AssistantPill('Kapasite'),
                _AssistantPill('PT randevuları'),
                _AssistantPill('Vardiyalar'),
                _AssistantPill('Üyelikler'),
              ],
            ),
          ],
        ),
      );
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.category,
    required this.prompt,
    required this.onPressed,
  });

  final String category;
  final String prompt;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => _AssistantPanel(
        onTap: onPressed,
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _AssistantPill(category),
            const SizedBox(height: 6),
            Text(prompt,
                style: const TextStyle(
                    color: AppTheme.accent, fontWeight: FontWeight.w700)),
            const Spacer(),
            const SizedBox(height: 8),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(Icons.add_comment_outlined,
                    color: AppTheme.controlBorder, size: 16),
                Icon(Icons.arrow_forward_rounded,
                    color: AppTheme.controlBorder, size: 16),
              ],
            ),
          ],
        ),
      );
}

class _AssistantPill extends StatelessWidget {
  const _AssistantPill(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: AppTheme.panelRaised,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.line.withValues(alpha: .45)),
        ),
        child: Text(label,
            style: const TextStyle(color: AppTheme.ink, fontSize: 11)),
      );
}

class _AssistantPanel extends StatelessWidget {
  const _AssistantPanel({
    required this.child,
    this.color = AppTheme.panel,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
  });

  final Widget child;
  final Color color;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
        color: color,
        elevation: 2,
        shadowColor: AppTheme.accent.withValues(alpha: .16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: AppTheme.line.withValues(alpha: .5)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      );
}
