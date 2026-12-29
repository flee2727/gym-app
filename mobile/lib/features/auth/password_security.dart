import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

/// This exception never contains a password, hash, or network response.
class PasswordSecurityException implements Exception {
  const PasswordSecurityException(this.message);
  final String message;
}

String? validateNewPassword(String? value) {
  if (value == null || value.runes.length < 12) {
    return 'En az 12 karakterli, benzersiz bir şifre seç.';
  }
  if (utf8.encode(value).length > 72) {
    return 'Şifre UTF-8 olarak en fazla 72 bayt olmalı.';
  }
  if (value.trim().isEmpty) return 'Yalnızca boşluk kullanılamaz.';
  return null;
}

/// Pwned Passwords k-anonymity check, only for completed NEW passwords.
/// SHA-1 is used for lookup only; Supabase stores salted bcrypt hashes.
Future<void> verifyNewPassword(String password, {http.Client? client}) async {
  final validation = validateNewPassword(password);
  if (validation != null) throw PasswordSecurityException(validation);
  final digest = sha1.convert(utf8.encode(password)).toString().toUpperCase();
  final prefix = digest.substring(0, 5);
  final suffix = digest.substring(5);
  final transport = client ?? http.Client();
  const unavailable = PasswordSecurityException(
    'Şifre güvenliği doğrulanamadı. İnternet bağlantını kontrol edip tekrar dene.',
  );
  try {
    final request = http.Request(
      'GET', Uri.https('api.pwnedpasswords.com', '/range/$prefix'),
    )..followRedirects = false;
    request.headers['Add-Padding'] = 'true';
    request.headers['User-Agent'] = 'H2HFITNESS-password-safety/1.0';
    final result = await (() async {
      final response = await transport.send(request);
      return http.Response.fromStream(response);
    })().timeout(const Duration(seconds: 12));
    if (result.statusCode != 200) throw unavailable;
    final rowPattern = RegExp(r'^([0-9A-Fa-f]{35}):([0-9]+)$');
    var validRows = 0;
    var compromised = false;
    for (final raw in const LineSplitter().convert(result.body)) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      final row = rowPattern.firstMatch(line);
      if (row == null) throw unavailable;
      final count = int.tryParse(row.group(2)!);
      if (count == null) throw unavailable;
      validRows++;
      if (row.group(1)!.toUpperCase() == suffix && count > 0) {
        compromised = true;
      }
    }
    if (validRows == 0) throw unavailable;
    if (compromised) {
      throw const PasswordSecurityException(
        'Bu şifre bilinen veri sızıntılarında bulundu. Başka, benzersiz bir şifre seç.',
      );
    }
  } on PasswordSecurityException {
    rethrow;
  } catch (_) {
    throw unavailable;
  } finally {
    if (client == null) transport.close();
  }
}
