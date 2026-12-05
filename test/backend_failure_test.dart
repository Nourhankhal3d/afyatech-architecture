import 'package:flutter_test/flutter_test.dart';

import 'package:afyatech_architecture/PaymentModule/External/backend_failure.dart';

void main() {
  test('maps callable error codes', () {
    expect(
      BackendFailure.fromCode('unauthenticated').kind,
      BackendFailureKind.unauthenticated,
    );
    expect(
      BackendFailure.fromCode('permission-denied').kind,
      BackendFailureKind.permissionDenied,
    );
    expect(
      BackendFailure.fromCode('not-found').kind,
      BackendFailureKind.notFound,
    );
    expect(
      BackendFailure.fromCode('failed-precondition').kind,
      BackendFailureKind.failedPrecondition,
    );
    expect(
      BackendFailure.fromCode('invalid-argument').kind,
      BackendFailureKind.invalidArgument,
    );
    expect(
      BackendFailure.fromCode('already-exists').kind,
      BackendFailureKind.alreadyExists,
    );
    expect(
      BackendFailure.fromCode('deadline-exceeded').kind,
      BackendFailureKind.unavailable,
    );
    expect(
      BackendFailure.fromCode('something-else').kind,
      BackendFailureKind.unknown,
    );
  });

  test('recognises the missing gateway', () {
    final f = BackendFailure.fromCode(
      'failed-precondition',
      'No payment gateway is configured yet',
    );
    expect(f.isGatewayNotConfigured, isTrue);
    expect(f.errorKey, 'gateway_not_configured');
    expect(
      BackendFailure.fromCode(
        'failed-precondition',
        'The hold has expired',
      ).errorKey,
      'failedPrecondition',
    );
  });
}
