import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

const _months = [
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık',
];

DateTime? activityTime(Object? value) =>
    DateTime.tryParse(value?.toString() ?? '')?.toLocal();

Map<DateTime?, List<Map<String, dynamic>>> activityByDay(
  Iterable<Map<String, dynamic>> records,
) {
  final groups = <DateTime?, List<Map<String, dynamic>>>{};
  for (final row in records) {
    final time = activityTime(row['created_at']);
    final date = time == null ? null : DateUtils.dateOnly(time);
    (groups[date] ??= []).add(row);
  }
  return groups;
}

String activityDayLabel(DateTime? day, DateTime now) {
  if (day == null) return 'Tarihi belirsiz kayıtlar';
  final year = day.year == now.year ? '' : ' ${day.year}';
  final label = '${day.day} ${_months[day.month - 1]}$year';
  return DateUtils.isSameDay(day, now) ? 'Bugün, $label' : label;
}

class ActivityFilterChip extends StatelessWidget {
  const ActivityFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) => ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        selectedColor: AppTheme.accent,
        backgroundColor: AppTheme.panelRaised,
        shape: const StadiumBorder(),
        side: BorderSide(
          color: selected ? AppTheme.accent : AppTheme.controlBorder,
        ),
        labelStyle: TextStyle(
          color: selected ? AppTheme.onAccent : AppTheme.ink,
          fontWeight: FontWeight.w700,
        ),
        onSelected: (_) => onSelected(),
      );
}

class ActivityDayCard extends StatelessWidget {
  const ActivityDayCard({super.key, required this.label, required this.rows});

  final String label;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(
                label,
                style: const TextStyle(
                  color: AppTheme.accent,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        indent: 14,
                        endIndent: 14,
                        color: AppTheme.line.withValues(alpha: .55),
                      ),
                    rows[i],
                  ],
                ],
              ),
            ),
          ],
        ),
      );
}
