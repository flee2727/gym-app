// Match PostgreSQL calendar-month addition, including short months.
String? monthlyProgramEnd(Map<String, dynamic> plan) {
  final actual = plan['ends_on']?.toString();
  if (actual != null && actual.isNotEmpty) return actual;
  final start = DateTime.tryParse(plan['starts_on']?.toString() ?? '');
  if (start == null) return null;
  final last = DateTime.utc(start.year, start.month + 2, 0).day;
  final next = DateTime.utc(start.year, start.month + 1, start.day > last ? last : start.day);
  return next.subtract(const Duration(days: 1)).toIso8601String().substring(0, 10);
}

/// Calendar dates are returned by Postgres as ISO dates (inclusive end).
String? programPeriodLabel(Map<String, dynamic> plan) {
  String? format(Object? raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '');
    if (date == null) return null;
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }
  final start = format(plan['starts_on']);
  final end = format(monthlyProgramEnd(plan));
  return start == null ? null : end == null ? start : '$start – $end';
}

String programPeriodStatus(Map<String, dynamic> plan, {DateTime? now}) {
  if (plan['active'] != true) return 'Arşiv';
  // Match the salon's Europe/Istanbul calendar day (UTC+03:00).
  final today = (now ?? DateTime.now()).toUtc().add(const Duration(hours: 3)).toIso8601String().substring(0, 10);
  final start = plan['starts_on']?.toString();
  final end = monthlyProgramEnd(plan);
  if (start != null && start.compareTo(today) > 0) return 'Yaklaşan';
  if (end != null && end.compareTo(today) < 0) return 'Arşiv';
  return 'Aktif';
}
