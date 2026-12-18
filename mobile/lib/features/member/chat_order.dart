/// A deterministic ordering for server-created timestamps, newest first.
List<Map<String, dynamic>> newestMessagesFirst(
  Iterable<Map<String, dynamic>> messages,
) {
  final rows = messages.toList();
  rows.sort((a, b) {
    final at = DateTime.tryParse(a['created_at']?.toString() ?? '');
    final bt = DateTime.tryParse(b['created_at']?.toString() ?? '');
    if (at == null && bt != null) return 1;
    if (at != null && bt == null) return -1;
    final time = at == null || bt == null ? 0 : bt.compareTo(at);
    if (time != 0) return time;
    return (b['id']?.toString() ?? '').compareTo(a['id']?.toString() ?? '');
  });
  return rows;
}
