import 'package:supabase_flutter/supabase_flutter.dart';

String functionErrorMessage(Object error, {required String fallback}) {
  if (error is! FunctionException) return fallback;
  final details = error.details;
  final message = details is Map ? details['error'] : null;
  // Only exact, application-owned messages may cross the client boundary.
  if (error.status == 403 && message == 'AI kullanım izni gerekli') {
    return 'AI kullanım izni gerekli';
  }
  switch (error.status) {
    case 400:
      return 'İstek geçersiz. Lütfen bilgileri kontrol edin.';
    case 401:
      return 'Oturumunuzu yenileyin.';
    case 403:
      return 'Bu işlem için yetki veya izin gerekli.';
    case 413:
      return 'İstek çok büyük.';
    case 429:
      return 'İstek sınırına ulaşıldı. Daha sonra tekrar deneyin.';
    default:
      return fallback;
  }
}
