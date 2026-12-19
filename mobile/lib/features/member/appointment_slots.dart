/// Generate one-hour candidate appointments from published salon-local hours.
/// Availability is not a reservation: the server rechecks every selected slot.
List<DateTime> publishedAppointmentSlots(List<Map<String, dynamic>> availability,
    {required DateTime now, int days = 14}) {
  final salonNow = now.toUtc().add(const Duration(hours: 3));
  final first = DateTime.utc(salonNow.year, salonNow.month, salonNow.day);
  int? minute(Object? raw) {
    final pieces = (raw?.toString() ?? '').split(':');
    if (pieces.length < 2) return null;
    final h = int.tryParse(pieces[0]), m = int.tryParse(pieces[1]);
    return h == null || m == null || h < 0 || h > 24 || m < 0 || m > 59 ? null : h * 60 + m;
  }
  final slots = <DateTime>{};
  for (var d = 0; d < days; d++) {
    final date = first.add(Duration(days: d));
    for (final row in availability) {
      if (row['weekday'] != date.weekday) continue;
      final start = minute(row['starts_at']), end = minute(row['ends_at']);
      if (start == null || end == null) continue;
      for (var m = start; m + 60 <= end && m + 60 < 1440; m += 60) {
        final instant = date.add(Duration(minutes: m - 180));
        if (instant.isAfter(now.toUtc())) slots.add(instant);
      }
    }
  }
  return slots.toList()..sort();
}

String appointmentFailureMessage(String? code, String message) {
  if (message.contains('outside published PT availability')) return 'Seçtiğin saat PT’nin çalışma saatleri dışında.';
  if (message.contains('active membership')) return 'Üyeliğin randevu tarihini kapsamıyor.';
  if (message.contains('not assigned')) return 'Bu tarihte PT ataman aktif değil.';
  if (message.contains('already has an appointment') || message.contains('Schedule overlaps') || code == '23P01') return 'Bu saat artık uygun değil. Başka bir saat seç.';
  if (message.contains('outside the allowed range')) return 'Geçerli bir gelecek tarihi seç.';
  if (code == '42501') return 'Randevu için yetki doğrulanamadı. Salonla iletişime geç.';
  return 'PT randevu talebi gönderilemedi. Bağlantını kontrol edip tekrar dene.';
}
