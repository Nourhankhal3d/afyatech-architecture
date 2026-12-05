class CancellationPolicy {
  const CancellationPolicy({
    this.freeCancellationWindow = const Duration(hours: 24),
  });

  /// Defined by the doctor (FR-049).
  final Duration freeCancellationWindow;

  /// FR-050: the fee is credited to the account balance when the patient cancels
  /// at least [freeCancellationWindow] before the slot.
  bool isEligibleForCredit({
    required DateTime slotStart,
    required DateTime now,
  }) => slotStart.difference(now) >= freeCancellationWindow;
}
