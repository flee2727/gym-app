import 'package:supabase_flutter/supabase_flutter.dart';

String functionErrorMessage(
  Object error, {
  required String fallback,
}) {
  if (error is FunctionException) {
    final details = error.details;
    if (details is Map && details['error'] != null) {
      final message = details['error'].toString().trim();
      if (message.isNotEmpty) return message;
    }
    if (details is String && details.trim().isNotEmpty) return details.trim();
    final reason = error.reasonPhrase?.trim();
    if (reason != null && reason.isNotEmpty) return reason;
    return 'Sunucu hatası (${error.status}).';
  }
  return fallback;
}
