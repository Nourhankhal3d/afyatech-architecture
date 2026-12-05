import 'package:flutter_test/flutter_test.dart';

import 'package:afyatech_architecture/BookingModule/Logic/cancellation_policy.dart';

void main() {
  const policy = CancellationPolicy();
  final slot = DateTime(2026, 12, 10, 12);

  test('credit when cancelled at least 24 hours before the slot', () {
    expect(
      policy.isEligibleForCredit(
        slotStart: slot,
        now: DateTime(2026, 12, 9, 12),
      ),
      isTrue,
    );
  });

  test('no credit when cancelled later', () {
    expect(
      policy.isEligibleForCredit(
        slotStart: slot,
        now: DateTime(2026, 12, 9, 12, 1),
      ),
      isFalse,
    );
  });
}
