import 'package:connect_well_nepal/models/user_model.dart';
import 'package:connect_well_nepal/services/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only supported invitation roles can be used', () {
    expect(clinicInviteRole('patient'), UserRole.patient);
    expect(clinicInviteRole('doctor'), UserRole.doctor);
    expect(clinicInviteRole('careProvider'), UserRole.careProvider);
    for (final role in [null, '', 'admin', 'guest', 'hospital', 1]) {
      expect(clinicInviteRole(role), isNull);
    }
  });
}
