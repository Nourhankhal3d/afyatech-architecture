// Payment port, the TypeScript twin of lib/PaymentModule/External/payment_adapter.dart (MOD-1).
// One class per gateway implements it. No concrete gateway is included: it needs a merchant
// account and secrets that must come from Secret Manager, never from this repository.

export interface PaymentSession {
  reference: string;
  checkoutUrl: string;
}

export interface PaymentGateway {
  /** A repeated request with the same idempotencyKey returns the same charge (REL-2). */
  createPayment(args: { idempotencyKey: string; amountPiasters: number; bookingId: string }): Promise<PaymentSession>;
  refund(args: { paymentReference: string; amountPiasters: number; idempotencyKey: string }): Promise<void>;
}
