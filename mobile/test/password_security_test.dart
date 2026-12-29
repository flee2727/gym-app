import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:gym_app/features/auth/password_security.dart';

void main() {
  const sample = 'synthetic-test-password-92';
  final hash = sha1.convert(utf8.encode(sample)).toString().toUpperCase();
  final suffix = hash.substring(5);

  test('new password length and bcrypt byte boundaries', () {
    expect(validateNewPassword('short'), isNotNull);
    expect(validateNewPassword(List.filled(20, ' ').join()), isNotNull);
    expect(validateNewPassword(List.filled(73, 'a').join()), isNotNull);
    expect(validateNewPassword(List.filled(37, 'ş').join()), isNotNull);
    expect(validateNewPassword(sample), isNull);
  });

  test('only a five-character prefix is sent over HTTPS; no raw password', () async {
    final client = MockClient((req) async {
      expect(req.url.scheme, 'https');
      expect(req.url.host, 'api.pwnedpasswords.com');
      expect(req.url.path, '/range/${hash.substring(0, 5)}');
      expect(req.body, isEmpty);
      expect(req.url.toString(), isNot(contains(sample)));
      expect(req.url.toString(), isNot(contains(hash)));
      expect(req.headers.entries.any((e) => e.key.toLowerCase() == 'add-padding' && e.value == 'true'), isTrue);
      return http.Response('$suffix:0', 200);
    });
    await verifyNewPassword(sample, client: client);
  });

  test('positive breach matches are rejected', () async {
    final client = MockClient((_) async => http.Response('$suffix:123', 200));
    await expectLater(verifyNewPassword(sample, client: client),
      throwsA(isA<PasswordSecurityException>()));
  });

  test('network errors and malformed or empty responses fail closed', () async {
    for (final response in [
      http.Response('error', 503), http.Response('', 200),
      http.Response('not a valid row', 200),
    ]) {
      final client = MockClient((_) async => response);
      await expectLater(verifyNewPassword(sample, client: client),
        throwsA(isA<PasswordSecurityException>()));
    }
    final client = MockClient((_) async => throw Exception('offline'));
    await expectLater(verifyNewPassword(sample, client: client),
      throwsA(isA<PasswordSecurityException>()));
  });
}
