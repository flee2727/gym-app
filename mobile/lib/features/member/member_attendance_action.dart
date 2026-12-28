import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_motion.dart';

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
    final checking = _busy || _loading;
    final status = _loading
        ? 'Salon durumu kontrol ediliyor…'
        : switch (inside) {
            true => 'Salondasın',
            false => 'Salon dışındasın',
            null => 'Durum doğrulanamadı',
          };
    final label = _busy
        ? 'Kaydediliyor…'
        : _loading
            ? 'Kontrol ediliyor…'
            : switch (inside) {
                true => 'Salondan Ayrıldım',
                false => 'Salona Geldim',
                null => 'Tekrar dene',
              };
    final actionIcon = checking
        ? Icons.hourglass_empty_rounded
        : switch (inside) {
            true => Icons.logout,
            false => Icons.login,
            null => Icons.refresh,
          };

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppTheme.line),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 7, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(inside == true
                    ? Icons.check_circle_outline
                    : Icons.location_on_outlined),
                const SizedBox(width: 10),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: motionDuration(context, 180),
                    layoutBuilder: (current, previous) => Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        ...previous
                            .map((widget) => ExcludeSemantics(child: widget)),
                        if (current != null) current
                      ],
                    ),
                    child: Text(status,
                        key: ValueKey(status),
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
                IconButton(
                  tooltip: 'Durumu yenile',
                  onPressed: checking ? null : () => _refresh(),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: 4),
            FilledButton.icon(
              key: const ValueKey('member-attendance-action'),
              onPressed: checking
                  ? null
                  : retry
                      ? () => _refresh()
                      : _toggle,
              icon: MotionIcon(actionIcon, size: 18),
              label: Text(label),
            ),
            if (_message case final message?) ...[
              const SizedBox(height: 8),
              Text(message,
                  style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
            ],
          ],
        ),
      ),
    );
  }
}
