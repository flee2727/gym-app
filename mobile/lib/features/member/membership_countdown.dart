import 'dart:async';

import 'package:flutter/material.dart';

/// Use the salon's Türkiye calendar, regardless of the phone's time zone.
DateTime _salonDay(DateTime value) {
  final local = value.toUtc().add(const Duration(hours: 3));
  return DateTime.utc(local.year, local.month, local.day);
}

int membershipDaysRemaining(DateTime end, DateTime now) {
  if (!end.isAfter(now)) return 0;
  final days = _salonDay(end).difference(_salonDay(now)).inDays;
  return days < 0 ? 0 : days;
}

String membershipStatusLabel(String? status, DateTime? start, DateTime? end, DateTime now) {
  if (end == null || status == null) return 'Kayıt yok';
  if (status == 'frozen') return 'Donduruldu';
  if (status == 'ended' || !end.isAfter(now)) return 'Süresi doldu';
  if (start != null && start.isAfter(now)) return 'Başlayacak';
  return status == 'active' ? 'Aktif' : 'Üyelik pasif';
}

String membershipCountdownLabel(String? status, DateTime? start, DateTime? end, DateTime now) {
  final label = membershipStatusLabel(status, start, end, now);
  if (label == 'Süresi doldu') return '0 gün';
  if (label != 'Aktif' || end == null) return label;
  final days = membershipDaysRemaining(end, now);
  return days == 0 ? 'Son gün' : '$days gün';
}

/// Recalculate from the immutable expiry date; no daily database writes.
class MembershipClock extends StatefulWidget {
  const MembershipClock({super.key, required this.builder});
  final Widget Function(BuildContext context, DateTime now) builder;
  @override
  State<MembershipClock> createState() => _MembershipClockState();
}

class _MembershipClockState extends State<MembershipClock> with WidgetsBindingObserver {
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) setState(() {});
  }
  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => widget.builder(context, DateTime.now());
}
