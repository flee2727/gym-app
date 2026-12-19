import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';

class MemberAttendanceAction extends StatefulWidget {
  const MemberAttendanceAction({super.key, this.loader, this.action, this.requestTimeout = const Duration(seconds: 12)});
  final Future<bool> Function()? loader;
  final Future<void> Function(bool isInside)? action;
  final Duration requestTimeout;
  @override
  State<MemberAttendanceAction> createState() => _MemberAttendanceActionState();
}

class _MemberAttendanceActionState extends State<MemberAttendanceAction> with WidgetsBindingObserver {
  bool? _inside;
  bool _busy = false;
  bool _loading = true;
  String? _message;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_busy) _refresh();
  }

  Future<bool> _load() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) throw StateError('Oturum bulunamadı');
    final row = await client.from('checkins').select('id')
      .eq('member_id', uid).isFilter('checked_out_at', null)
      .order('checked_in_at', ascending: false).limit(1).maybeSingle();
    return row != null;
  }

  Future<void> _refresh({String? keepMessage}) async {
    final request = ++_generation;
    setState(() { _loading = true; _message = keepMessage; });
    try {
      final inside = await Future<bool>.sync(widget.loader ?? _load).timeout(widget.requestTimeout);
      if (mounted && request == _generation) setState(() { _inside = inside; _loading = false; });
    } catch (_) {
      if (mounted && request == _generation) setState(() {
        _inside = null; _loading = false;
        _message = keepMessage ?? 'Salon durumu alınamadı. Tekrar deneyebilirsin.';
      });
    }
  }

  Future<void> _toggle() async {
    final previous = _inside;
    if (_busy || _loading || previous == null) return;
    setState(() { _busy = true; _message = null; });
    try {
      final action = widget.action;
      if (action != null) {
        await action(previous).timeout(widget.requestTimeout);
      } else {
        await Supabase.instance.client.rpc(previous ? 'member_checkout' : 'member_checkin').timeout(widget.requestTimeout);
      }
      if (!mounted) return;
      setState(() {
        _inside = !previous;
        _message = previous ? 'Salondan ayrılışın kaydedildi.' : 'Salona girişin kaydedildi.';
      });
    } catch (error) {
      if (!mounted) return;
      final message = error.toString().contains('No valid active membership')
        ? 'Geçerli aktif üyeliğin bulunamadı. Resepsiyonla görüş.'
        : error is TimeoutException
          ? 'Sunucudan yanıt alınamadı. Durum yeniden kontrol ediliyor.'
          : 'İşlem kaydedilemedi. Durum yeniden kontrol ediliyor.';
      await _refresh(keepMessage: message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inside = _inside;
    final retry = inside == null;
    return Card(child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(inside == true ? Icons.check_circle_outline : Icons.location_on_outlined),
          const SizedBox(width: 10),
          Expanded(child: Text(_loading ? 'Salon durumu kontrol ediliyor…' :
            inside == true ? 'Salondasın' : retry ? 'Durum doğrulanamadı' : 'Salon dışındasın',
            style: const TextStyle(fontWeight: FontWeight.w800))),
          IconButton(tooltip: 'Durumu yenile', onPressed: _busy || _loading ? null : () => _refresh(), icon: const Icon(Icons.refresh)),
        ]),
        const SizedBox(height: 4),
        FilledButton.icon(
          key: const ValueKey('member-attendance-action'),
          onPressed: _busy || _loading ? null : retry ? () => _refresh() : _toggle,
          icon: _busy || _loading
            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(retry ? Icons.refresh : inside == true ? Icons.logout : Icons.login),
          label: Text(_busy ? 'Kaydediliyor…' : _loading ? 'Kontrol ediliyor…' : retry ? 'Tekrar dene' : inside == true ? 'Salondan Ayrıldım' : 'Salona Geldim'),
        ),
        if (_message != null) ...[
          const SizedBox(height: 8),
          Text(_message!, style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
        ],
      ]),
    ));
  }
}
