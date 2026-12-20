Map<String, dynamic>? currentMembership(
  Iterable<Map<String, dynamic>> rows, {
  DateTime? now,
}) {
  final reference = now ?? DateTime.now();
  for (final row in rows) {
    if (row['status'] != 'active') continue;
    final start = DateTime.tryParse(row['starts_at']?.toString() ?? '');
    final end = DateTime.tryParse(row['ends_at']?.toString() ?? '');
    if (start != null && end != null && !start.isAfter(reference) && end.isAfter(reference)) {
      return row;
    }
  }
  return null;
}

Map<String, dynamic>? latestMembership(Iterable<Map<String, dynamic>> rows) {
  Map<String, dynamic>? latest;
  DateTime? latestEnd;
  for (final row in rows) {
    final end = DateTime.tryParse(row['ends_at']?.toString() ?? '');
    if (end != null && (latestEnd == null || end.isAfter(latestEnd))) {
      latest = row;
      latestEnd = end;
    }
  }
  return latest;
}

Map<String, dynamic>? selectPreferredMembership(
  Iterable<Map<String, dynamic>> rows, {
  DateTime? now,
}) =>
    currentMembership(rows, now: now) ?? latestMembership(rows);
