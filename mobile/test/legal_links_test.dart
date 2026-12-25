import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/config/legal_links.dart';

void main() {
  test('legal pages point at public HTTPS pages', () {
    for (final (url, path) in [
      (privacyPolicyUrl, '/gym-app/privacy-policy.html'),
      (termsOfServiceUrl, '/gym-app/terms-of-service.html'),
      (accountDeletionUrl, '/gym-app/account-deletion.html'),
    ]) {
      final uri = Uri.parse(url);
      expect(uri.scheme, 'https');
      expect(uri.host, 'flee2727.github.io');
      expect(uri.path, path);
    }
    expect(supportEmail, contains('@'));
  });
}
