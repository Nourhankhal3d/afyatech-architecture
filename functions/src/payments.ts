import { createHmac, timingSafeEqual } from 'node:crypto';
import { audit, SYSTEM } from './audit.ts';
import { assertBranch, bookingPath, confirmInTx, isHoldActive, paymentPath, slotPath } from './booking.ts';
import type { PaymentGateway, PaymentSession } from './gateway.ts';
import type { Actor, Deps } from './store.ts';
import { BackendError } from './store.ts';

// Payment operations (docs/PHASE2_SERVER_OPERATIONS.md: 1, 3, 4, 5). Amounts are integer piasters.

/** SEC-4: HMAC-SHA256 over the raw body, constant-time comparison. An empty secret never verifies. */
export function isSignatureValid(secret: string, rawBody: string, signatureHex: string): boolean {
  if (secret.length === 0 || signatureHex.length === 0) return false;
  const expected = createHmac('sha256', secret).update(rawBody, 'utf8').digest();
  const given = Buffer.from(signatureHex.toLowerCase(), 'hex');
  return given.length === expected.length && timingSafeEqual(given, expected);
}

export interface PaymentEvent {
  eventId: string;
  bookingId: string;
  status: 'paid' | 'failed';
  amountPiasters: number;
  reference?: string;
}

/**
 * The normalized callback the gateway adapter must produce from the gateway's own payload.
 * Anything that does not match is rejected.
 */
export function parseEvent(rawBody: string): PaymentEvent | undefined {
  let j: unknown;
  try { j = JSON.parse(rawBody); } catch { return undefined; }
  if (typeof j !== 'object' || j === null) return undefined;
  const o = j as Record<string, unknown>;
  if (typeof o.eventId !== 'string' || o.eventId === '' || o.eventId.includes('/')) return undefined;
  if (typeof o.bookingId !== 'string' || o.bookingId === '' || o.bookingId.includes('/')) return undefined;
  if (o.status !== 'paid' && o.status !== 'failed') return undefined;
  if (typeof o.amountPiasters !== 'number' || !Number.isInteger(o.amountPiasters) || o.amountPiasters <= 0) return undefined;
  const reference = typeof o.reference === 'string' ? o.reference : undefined;
  return reference === undefined
    ? { eventId: o.eventId, bookingId: o.bookingId, status: o.status, amountPiasters: o.amountPiasters }
    : { eventId: o.eventId, bookingId: o.bookingId, status: o.status, amountPiasters: o.amountPiasters, reference };
}

export interface CallbackResult {
  http: 200 | 400 | 401 | 409;
  result:
    | 'bad_signature' | 'bad_payload' | 'duplicate' | 'payment_not_recorded' | 'amount_mismatch'
    | 'confirmed' | 'already_confirmed' | 'failed_recorded' | 'late_payment_refund_requested';
}

/**
 * Op 1 and 3. The signature is checked first. Each gateway event id is processed once. A paid
 * event confirms the booking only if the amount and reference match the payment record the
 * server created; if the booking or its slot is no longer available (hold expired, cancelled),
 * the payment is kept as paid and a refund request is opened for an administrator instead of
 * failing silently.
 */
export async function handlePaymentCallback(
  { store, now }: Deps, secret: string, rawBody: string, signature: string,
): Promise<CallbackResult> {
  if (!isSignatureValid(secret, rawBody, signature)) return { http: 401, result: 'bad_signature' };
  const ev = parseEvent(rawBody);
  if (ev === undefined) return { http: 400, result: 'bad_payload' };
  const auditId = store.newId('audit_logs');

  return store.runTransaction(async (tx): Promise<CallbackResult> => {
    const seen = await tx.get(`payment_events/${ev.eventId}`);
    if (seen !== undefined) return { http: 200, result: 'duplicate' };
    const payment = await tx.get(paymentPath(ev.bookingId));
    const booking = await tx.get(bookingPath(ev.bookingId));
    if (payment === undefined || booking === undefined) return { http: 409, result: 'payment_not_recorded' };
    const slot = await tx.get(slotPath(booking.slotId as string));
    const at = now();
    const record = (result: string) => tx.set(`payment_events/${ev.eventId}`, { bookingId: ev.bookingId, status: ev.status, result, at });
    const log = (action: string, details: Record<string, unknown> = {}) =>
      audit(tx, auditId, at, { actorId: SYSTEM.uid, actorRole: SYSTEM.role, action, subjectId: ev.bookingId, details: { eventId: ev.eventId, ...details } });

    if (ev.status === 'failed') {
      if (payment.status !== 'paid') tx.update(paymentPath(ev.bookingId), { status: 'failed' });
      record('failed_recorded'); log('payment_failed');
      return { http: 200, result: 'failed_recorded' };
    }

    const refMismatch = ev.reference !== undefined && payment.reference !== undefined && ev.reference !== payment.reference;
    if (payment.amountPiasters !== ev.amountPiasters || refMismatch) {
      record('amount_mismatch'); log('payment_rejected', { reason: refMismatch ? 'reference_mismatch' : 'amount_mismatch' });
      return { http: 200, result: 'amount_mismatch' };
    }
    if (payment.status === 'paid' && booking.status === 'confirmed') {
      record('already_confirmed');
      return { http: 200, result: 'already_confirmed' };
    }

    tx.update(paymentPath(ev.bookingId), { status: 'paid', paidAt: at });
    if (booking.status === 'paymentPending' && confirmInTx(tx, ev.bookingId, booking, slot)) {
      record('confirmed'); log('booking_confirmed_online');
      return { http: 200, result: 'confirmed' };
    }
    if (booking.status === 'confirmed') {
      record('already_confirmed'); log('payment_recorded');
      return { http: 200, result: 'already_confirmed' };
    }
    // Paid, but the booking expired/cancelled or its slot is gone: the money must go back.
    tx.merge(`refund_requests/${ev.bookingId}`, {
      paymentId: ev.bookingId, patientId: booking.patientId, amountPiasters: ev.amountPiasters,
      status: 'pending', origin: 'late_payment',
    });
    record('late_payment_refund_requested'); log('late_payment_refund_requested', { bookingStatus: booking.status });
    return { http: 200, result: 'late_payment_refund_requested' };
  });
}

/** Op 4 (FR-038, FR-044). The amount comes from the doctor's fee, never from the client. */
export async function startOnlinePayment(
  { store, now }: Deps, gateway: PaymentGateway, actor: Actor, bookingId: string,
): Promise<PaymentSession> {
  const auditId = store.newId('audit_logs');
  const reserved = await store.runTransaction(async (tx) => {
    const booking = await tx.get(bookingPath(bookingId));
    if (booking === undefined) throw new BackendError('not-found', 'Booking not found');
    if (booking.patientId !== actor.uid) throw new BackendError('permission-denied', 'Not your booking');
    if (booking.status !== 'paymentPending' || !isHoldActive(booking, now())) {
      throw new BackendError('failed-precondition', 'The booking is not waiting for payment');
    }
    const payment = await tx.get(paymentPath(bookingId));
    if (payment?.status === 'paid') throw new BackendError('already-exists', 'Already paid');
    const doctor = await tx.get(`doctors/${booking.doctorId as string}`);
    const fee = doctor?.consultationFeePiasters;
    if (typeof fee !== 'number' || !Number.isInteger(fee) || fee <= 0) {
      throw new BackendError('failed-precondition', 'The doctor has no consultation fee set');
    }
    const attempt = (typeof payment?.attempt === 'number' ? payment.attempt : 0) + 1;
    tx.merge(paymentPath(bookingId), {
      bookingId, doctorId: booking.doctorId, branchId: booking.branchId,
      amountPiasters: fee, method: 'online', status: 'pending', attempt,
    });
    audit(tx, auditId, now(), { actorId: actor.uid, actorRole: actor.role, action: 'payment_started', subjectId: bookingId, details: { attempt } });
    return { attempt, fee };
  });
  const session = await gateway.createPayment({
    idempotencyKey: `booking-${bookingId}-attempt-${reserved.attempt}`,
    amountPiasters: reserved.fee,
    bookingId,
  });
  await store.runTransaction(async (tx) => {
    tx.merge(paymentPath(bookingId), { reference: session.reference });
  });
  return session;
}

/** Op 5 (FR-040, FR-042): a receptionist of the branch records the in-clinic payment. Idempotent. */
export async function recordClinicPayment({ store, now }: Deps, actor: Actor, bookingId: string): Promise<void> {
  const auditId = store.newId('audit_logs');
  await store.runTransaction(async (tx) => {
    const booking = await tx.get(bookingPath(bookingId));
    if (booking === undefined) throw new BackendError('not-found', 'Booking not found');
    assertBranch(actor, booking.branchId as string);
    if (booking.status !== 'confirmed') throw new BackendError('failed-precondition', 'Only a confirmed booking can be paid at the clinic');
    const payment = await tx.get(paymentPath(bookingId));
    if (payment?.status === 'paid') return;
    const doctor = await tx.get(`doctors/${booking.doctorId as string}`);
    const fee = doctor?.consultationFeePiasters;
    if (typeof fee !== 'number' || !Number.isInteger(fee) || fee <= 0) {
      throw new BackendError('failed-precondition', 'The doctor has no consultation fee set');
    }
    tx.merge(paymentPath(bookingId), {
      bookingId, doctorId: booking.doctorId, branchId: booking.branchId,
      amountPiasters: fee, method: 'clinic', status: 'paid', paidAt: now(), recordedBy: actor.uid,
    });
    audit(tx, auditId, now(), { actorId: actor.uid, actorRole: actor.role, action: 'clinic_payment_recorded', subjectId: bookingId });
  });
}
