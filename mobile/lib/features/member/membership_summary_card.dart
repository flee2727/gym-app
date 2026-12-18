import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'membership_countdown.dart';

class MembershipSummaryCard extends StatelessWidget {
  const MembershipSummaryCard({super.key, required this.status, required this.start, required this.end, this.onOpen, this.title = 'Üyelik'});
  final String? status;
  final DateTime? start, end;
  final VoidCallback? onOpen;
  final String title;

  String _date(DateTime value) {
    final date = value.toUtc().add(const Duration(hours: 3));
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  @override
  Widget build(BuildContext context) => MembershipClock(builder: (context, now) {
    final label = membershipStatusLabel(status, start, end, now);
    final remaining = membershipCountdownLabel(status, start, end, now);
    final active = label == 'Aktif';
    final duration = start != null && end != null ? end!.difference(start!).inSeconds : 0;
    final fraction = active && duration > 0 ? (end!.difference(now).inSeconds / duration).clamp(0.0, 1.0).toDouble() : null;
    final tone = active ? const Color(0xFF1C693F) : label == 'Süresi doldu' ? const Color(0xFF963832) : const Color(0xFF51545A);
    const detailColor = Color(0xFF505256);
    return Card(
      color: AppTheme.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusCard)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 10, 10, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.card_membership_outlined, size: 19, color: AppTheme.navy),
            const SizedBox(width: 7),
            Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppTheme.navy, fontWeight: FontWeight.w700))),
            if (onOpen != null) IconButton(
              onPressed: onOpen, tooltip: 'Üyelik kartı',
              icon: const Icon(Icons.chevron_right_rounded, color: AppTheme.navy),
            ),
          ]),
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            if (active || label == 'Süresi doldu') Expanded(child: Text(remaining, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppTheme.navy, fontSize: 19, fontWeight: FontWeight.w800, height: 1.1, letterSpacing: -.5))),
            if (active || label == 'Süresi doldu') const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(color: tone.withValues(alpha: .10), borderRadius: BorderRadius.circular(20)),
              child: Text(label, style: TextStyle(color: tone, fontWeight: FontWeight.w700, fontSize: 12)),
            ),
          ]),
          if (end != null) Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Bitiş: ${_date(end!)}', style: const TextStyle(color: detailColor, fontSize: 12)),
          ),
          if (fraction != null) ...[
            const SizedBox(height: 10),
            Semantics(label: 'Üyelik süresi', value: '%${(fraction * 100).round()} kaldı',
              child: ClipRRect(borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: fraction, minHeight: 4,
                  backgroundColor: const Color(0xFFDADAD8), color: AppTheme.navy))),
          ],
        ]),
      ),
    );
  });
}
