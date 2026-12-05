import { audit, SYSTEM } from './audit.ts';
import { bookingPath, paymentPath } from './booking.ts';
import type { PaymentGateway } from './gateway.ts';
import type { Actor, Deps } from './store.ts';
import { asDate, BackendError } from './store.ts';

// Refund operations (docs/PHASE2_SERVER_OPERATIONS.md: 7).

const DEFAULT_FREE_CANCELLATION_HOURS = 24; // CancellationPolicy.freeCancellationWindow

/**
 * FR-050: when a booking is cancelled in time, the online fee goes to the patient's account
 * balance. Runs from a trigger on the booking. Safe to repeat: the payment records `creditedAt`.
 * A cancellation too close to the slot gets no automatic credit; the patient can still request a
 * refund (FR-054).
 */
export async function creditOnCancellation({ store, now }: Deps, bookingId: string): Promise<'credited' | 'skipped'> {
  const auditId = store.newId('audit_logs');
  return store.runTransaction(async (tx) => {
    const booking = await tx.get(bookingPath(bookingId));
    const payment = await tx.get(paymentPath(bookingId));
    if (booking === undefined || payment === undefined || booking.status !== 'cancelled') return 'skipped';
    if (payment.method !== 'online' || payment.status !== 'paid' || payment.creditedAt !== undefined) return 'skipped';
    if ((await tx.get(`refund_requests/${bookingId}`)) !== undefined) return 'skipped'; // money is already being returned
    const doctor = await tx.get(`doctors/${booking.doctorId as string}`);
    const hours = typeof doctor?.cancellationHours === 'number' ? doctor.cancellationHours : DEFAULT_FREE_CANCELLATION_HOURS;
    const slotStart = asDate(booking.slotStart);
    if (slotStart === undefined || slotStart.getTime() - now().getTime() < hours * 3_600_000) return 'skipped';
    const amount = payment.amountPiasters;
    if (typeof amount !== 'number' || !Number.isInteger(amount) || amount <= 0) return 'skipped';
    const patientId = booking.patientId as string;
    const balance = await tx.get(`account_balances/${patientId}`);
    const current = typeof balance?.amountPiasters === 'number' ? balance.amountPiasters : 0;
    tx.merge(`account_balances/${patientId}`, { amountPiasters: current + amount, updatedAt: now() });
    tx.update(paymentPath(bookingId), { creditedAt: now(), creditedPiasters: amount });
    audit(tx, auditId, now(), {
      actorId: SYSTEM.uid, actorRole: SYSTEM.role, action: 'balance_credited', subjectId: bookingId,
      details: { patientId, amountPiasters: amount },
    });
    return 'credited';
  });
}

/**
 * FR-055: an administrator processes a refund request through the gateway. The request is
 * claimed first (pending -> processing), so two clicks cannot refund twice; the gateway call is
 * idempotent too. A gateway error puts the request back to pending.
 */
export async function processRefund(
  { store, now }: Deps, gateway: PaymentGateway, actor: Actor, refundId: string,
): Promise<void> {
  if (actor.role !== 'administrator') throw new BackendError('permission-denied', 'Administrators only');
  const claimAudit = store.newId('audit_logs');
  const claim = await store.runTransaction(async (tx) => {
    const req = await tx.get(`refund_requests/${refundId}`);
    if (req === undefined) throw new BackendError('not-found', 'Refund request not found');
    if (req.status === 'processed') return undefined; // already done
    if (req.status !== 'pending') throw new BackendError('failed-precondition', `Refund request is ${String(req.status)}`);
    const paymentId = req.paymentId as string;
    const payment = await tx.get(paymentPath(paymentId));
    const amount = req.amountPiasters;
    if (payment === undefined || payment.status !== 'paid') throw new BackendError('failed-precondition', 'The payment is not paid');
    if (payment.method !== 'online' || typeof payment.reference !== 'string') {
      throw new BackendError('failed-precondition', 'Only an online payment can be refunded through the gateway');
    }
    if (payment.creditedAt !== undefined) throw new BackendError('failed-precondition', 'The fee was already credited to the balance');
    if (typeof amount !== 'number' || !Number.isInteger(amount) || amount <= 0 || amount > (payment.amountPiasters as number)) {
      throw new BackendError('failed-precondition', 'Invalid refund amount');
    }
    tx.update(`refund_requests/${refundId}`, { status: 'processing' });
    audit(tx, claimAudit, now(), { actorId: actor.uid, actorRole: actor.role, action: 'refund_started', subjectId: refundId });
    return { paymentId, reference: payment.reference, amount };
  });
  if (claim === undefined) return;

  const doneAudit = store.newId('audit_logs');
  try {
    await gateway.refund({ paymentReference: claim.reference, amountPiasters: claim.amount, idempotencyKey: `refund-${refundId}` });
  } catch (e) {
    await store.runTransaction(async (tx) => {
      tx.update(`refund_requests/${refundId}`, { status: 'pending', lastError: e instanceof Error ? e.message : 'gateway error' });
      audit(tx, doneAudit, now(), { actorId: actor.uid, actorRole: actor.role, action: 'refund_failed', subjectId: refundId });
    });
    throw new BackendError('unavailable', 'The gateway refused or failed the refund; it can be retried');
  }
  await store.runTransaction(async (tx) => {
    tx.update(`refund_requests/${refundId}`, { status: 'processed', processedAt: now(), processedBy: actor.uid });
    tx.update(paymentPath(claim.paymentId), { status: 'refunded' });
    audit(tx, doneAudit, now(), {
      actorId: actor.uid, actorRole: actor.role, action: 'refund_processed', subjectId: refundId,
      details: { amountPiasters: claim.amount },
    });
  });
}
