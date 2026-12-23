import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/config/legal_links.dart';

void main() {
  test('privacy policy points at the public HTTPS page', () {
    final uri = Uri.parse(privacyPolicyUrl);
    expect(uri.scheme, 'https');
    expect(uri.host, 'flee2727.github.io');
    expect(uri.path, '/gym-app/privacy-policy.html');
  });
}
