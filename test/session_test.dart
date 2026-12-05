import 'package:flutter_test/flutter_test.dart';

import 'package:afyatech_architecture/app/session.dart';

void main() {
  test('role is lowercased so the legacy "Patient" works', () {
    expect(Session.fromUser('u', {'role': 'Patient'})!.role, 'patient');
  });
  test('branches come from the server record only', () {
    final s = Session.fromUser('u', {
      'role': 'receptionist',
      'branchIds': ['b1', 3, 'b2'],
    })!;
    expect(s.branchIds, ['b1', 'b2']);
  });
  test('a user without a role has no session', () {
    expect(Session.fromUser('u', {}), isNull);
    expect(Session.fromUser('u', null), isNull);
    expect(Session.fromUser('u', {'role': 5}), isNull);
  });
}
