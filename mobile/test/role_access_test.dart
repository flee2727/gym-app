import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/access/role_access.dart';

void main() {
  group('role-based application routing', () {
    test('only a trusted platform-admin claim opens platform console', () {
      expect(
        resolveAppDestination(role: 'member', isPlatformAdmin: true),
        AppDestination.platformAdmin,
      );
      expect(
        resolveAppDestination(role: 'member', isPlatformAdmin: false),
        AppDestination.member,
      );
    });

    test('owner, PT, dietitian and reception resolve to distinct workspaces', () {
      expect(resolveAppDestination(role: 'owner'), AppDestination.owner);
      expect(resolveAppDestination(role: 'pt'), AppDestination.personalTrainer);
      expect(resolveAppDestination(role: 'dietitian'), AppDestination.dietitian);
      expect(resolveAppDestination(role: 'reception'), AppDestination.reception);
    });

    test('member resolves only to member workspace', () {
      expect(resolveAppDestination(role: 'member'), AppDestination.member);
    });

    test('unknown or missing roles fail closed', () {
      expect(resolveAppDestination(role: null), isNull);
      expect(resolveAppDestination(role: 'admin'), isNull);
      expect(isSupportedAppRole('admin'), isFalse);
    });

    test('staff login accepts only owner and authorized staff roles', () {
      expect(isStaffAppRole('owner'), isTrue);
      expect(isStaffAppRole('pt'), isTrue);
      expect(isStaffAppRole('dietitian'), isTrue);
      expect(isStaffAppRole('reception'), isTrue);
      expect(isStaffAppRole('member'), isFalse);
      expect(isStaffAppRole('admin'), isFalse);
    });
  });
}
