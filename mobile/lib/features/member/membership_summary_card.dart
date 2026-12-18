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
    final tone = active ? AppTheme.success : label == 'Süresi doldu' ? AppTheme.danger : AppTheme.muted;
    return Card(child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.credit_card_rounded, size: 20, color: AppTheme.orange),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
          if (onOpen != null) IconButton(
            onPressed: onOpen, tooltip: 'Üyelik kartı', visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ]),
        const SizedBox(height: 5),
        Wrap(spacing: 12, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (active || label == 'Süresi doldu') Text(remaining, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(color: tone.withValues(alpha: .12), borderRadius: BorderRadius.circular(8)),
            child: Text(label, style: TextStyle(color: tone, fontWeight: FontWeight.w700, fontSize: 12)),
          ),
          if (end != null) Text('Bitiş: ${_date(end!)}', style: Theme.of(context).textTheme.bodySmall),
        ]),
        if (fraction != null) ...[
          const SizedBox(height: 10),
          Semantics(label: 'Üyelik süresi', value: '%${(fraction * 100).round()} kaldı',
            child: ClipRRect(borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: fraction, minHeight: 5, color: AppTheme.orange))),
        ],
      ]),
    ));
  });
}
