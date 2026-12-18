import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/auth/phone_auth_screen.dart';
void main() {
 test('normalizes Turkish mobile numbers and rejects invalid input', () {
   expect(normalizeTurkishMobile('0555 123 45 67'), '+905551234567');
   expect(normalizeTurkishMobile('+90 555 123 45 67'), '+905551234567');
   expect(normalizeTurkishMobile('00905551234567'), '+905551234567');
   expect(normalizeTurkishMobile('not a number'), isNull);
   expect(normalizeTurkishMobile('12345'), isNull);
 });
}
