import 'package:flutter_test/flutter_test.dart';

import 'package:afyatech_architecture/IdentityModule/Logic/verification_service.dart';

void main() {
  test('allowed transitions', () {
    expect(
      VerificationService.canTransition(
        VerificationStatus.pending,
        VerificationStatus.approved,
      ),
      isTrue,
    );
    expect(
      VerificationService.canTransition(
        VerificationStatus.pending,
        VerificationStatus.rejected,
      ),
      isTrue,
    );
    expect(
      VerificationService.canTransition(
        VerificationStatus.rejected,
        VerificationStatus.pending,
      ),
      isTrue,
    );
  });

  test(
    'an approved doctor cannot be moved, and a rejected one cannot be approved directly',
    () {
      expect(
        VerificationService.canTransition(
          VerificationStatus.approved,
          VerificationStatus.rejected,
        ),
        isFalse,
      );
      expect(
        VerificationService.canTransition(
          VerificationStatus.rejected,
          VerificationStatus.approved,
        ),
        isFalse,
      );
    },
  );
}
