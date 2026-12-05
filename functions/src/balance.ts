import { audit } from './audit.ts';
import { bookingPath, confirmInTx, isHoldActive, paymentPath, slotPath } from './booking.ts';
import type { Actor, Deps } from './store.ts';
import { BackendError } from './store.ts';

/**
 * FR-053: a patient pays the consultation fee of an own booking from the account balance.
 *
 * One transaction checks the caller, the booking, the hold, the payment, the fee (from the
 * doctor's record, never the client) and the balance; then it deducts the fee, writes the payment
 * as paid with method 'balance', confirms the booking and books the slot. The whole fee must be
 * covered by the balance: the documents do not describe a split between balance and card, so
 * none is offered. A repeat call after success changes nothing (no second deduction).
 */
export async function payWithBalance(
  { store, now }: Deps, actor: Actor, bookingId: string,
): Promise<{ status: 'paid' | 'already_paid'; balancePiasters: number }> {
  if (actor.role !== 'patient') throw new BackendError('permission-denied', 'Patients only');
  const auditId = store.newId('audit_logs');
  return store.runTransaction(async (tx) => {
    const booking = await tx.get(bookingPath(bookingId));
    if (booking === undefined) throw new BackendError('not-found', 'Booking not found');
    if (booking.patientId !== actor.uid) throw new BackendError('permission-denied', 'Not your booking');
    const balanceDoc = await tx.get(`account_balances/${actor.uid}`);
    const balance = typeof balanceDoc?.amountPiasters === 'number' && Number.isInteger(balanceDoc.amountPiasters)
      ? balanceDoc.amountPiasters : 0;
    const payment = await tx.get(paymentPath(bookingId));

    if (payment?.status === 'paid') {
      if (payment.method === 'balance' && booking.status === 'confirmed') return { status: 'already_paid', balancePiasters: balance };
      throw new BackendError('already-exists', 'Already paid');
    }
    if (booking.status !== 'paymentPending' || !isHoldActive(booking, now())) {
      throw new BackendError('failed-precondition', 'The booking is not waiting for payment');
    }
    // A gateway checkout may still complete; paying twice for one booking must not happen.
    if (payment?.method === 'online' && payment.status === 'pending') {
      throw new BackendError('failed-precondition', 'An online payment is in progress for this booking');
    }
    const doctor = await tx.get(`doctors/${booking.doctorId as string}`);
    const fee = doctor?.consultationFeePiasters;
    if (typeof fee !== 'number' || !Number.isInteger(fee) || fee <= 0) {
      throw new BackendError('failed-precondition', 'The doctor has no consultation fee set');
    }
    if (balance < fee) throw new BackendError('failed-precondition', 'The account balance does not cover the fee');
    const slot = await tx.get(slotPath(booking.slotId as string));
    if (!confirmInTx(tx, bookingId, booking, slot)) throw new BackendError('failed-precondition', 'The slot is no longer held');

    const at = now();
    tx.merge(`account_balances/${actor.uid}`, { amountPiasters: balance - fee, updatedAt: at });
    tx.merge(paymentPath(bookingId), {
      bookingId, doctorId: booking.doctorId, branchId: booking.branchId,
      amountPiasters: fee, method: 'balance', status: 'paid', paidAt: at,
    });
    audit(tx, auditId, at, {
      actorId: actor.uid, actorRole: actor.role, action: 'balance_payment', subjectId: bookingId,
      details: { amountPiasters: fee },
    });
    return { status: 'paid', balancePiasters: balance - fee };
  });
}
