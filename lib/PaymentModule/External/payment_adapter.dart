class PaymentSession {
  const PaymentSession({required this.reference, required this.checkoutUrl});

  final String reference;
  final Uri checkoutUrl;
}

/// Payment port. One class per gateway (Fawry, Stripe, ...) implements it, so a new
/// gateway touches no booking logic (MOD-1). Card data stays at the gateway (SEC-4).
abstract class PaymentAdapter {
  /// [idempotencyKey] makes a repeated request return the same charge (REL-2).
  Future<PaymentSession> createPayment({
    required String idempotencyKey,
    required int amountPiasters,
    required String bookingId,
  });

  Future<void> refund({
    required String paymentReference,
    required int amountPiasters,
    required String idempotencyKey,
  });
}
