import assert from 'node:assert/strict';
import { describe, test } from 'node:test';
import type { PaymentGateway } from '../src/gateway.ts';
import { handlePaymentCallback, isSignatureValid, recordClinicPayment, startOnlinePayment } from '../src/payments.ts';
import { admin, auditActions, event, minutes, patient, receptionist, seedHeld, seedPendingPayment, setup, sign, SECRET, doctor } from './helpers.ts';

const callback = (deps: ReturnType<typeof setup>['deps'], body: string, sig = sign(body)) =>
  handlePaymentCallback(deps, SECRET, body, sig);

describe('webhook signature (SEC-4)', () => {
  test('accepts a correct signature and rejects a wrong, tampered, empty or malformed one', () => {
    const body = event();
    assert.equal(isSignatureValid(SECRET, body, sign(body)), true);
    assert.equal(isSignatureValid(SECRET, body, sign(body).toUpperCase()), true);
    assert.equal(isSignatureValid(SECRET, body + ' ', sign(body)), false);
    assert.equal(isSignatureValid(SECRET, body, sign(body, 'other')), false);
    assert.equal(isSignatureValid(SECRET, body, ''), false);
    assert.equal(isSignatureValid(SECRET, body, 'zz'), false);
    assert.equal(isSignatureValid(SECRET, body, 'ab'), false);
  });
  test('an empty secret never verifies, even with the matching empty-key signature', () => {
    const body = event();
    assert.equal(isSignatureValid('', body, sign(body, '')), false);
  });
});

describe('payment callback', () => {
  test('a verified paid event confirms the booking, books the slot and marks the payment paid', async () => {
    const { store, deps } = setup(); seedHeld(store); seedPendingPayment(store);
    const r = await callback(deps, event());
    assert.deepEqual(r, { http: 200, result: 'confirmed' });
    assert.equal(store.read('bookings/bk1')!.status, 'confirmed');
    assert.equal(store.read('slots/slot-bk1')!.status, 'booked');
    assert.equal(store.read('payments/bk1')!.status, 'paid');
    assert.deepEqual(auditActions(store), ['booking_confirmed_online']);
  });
  test('a bad signature changes nothing and returns 401', async () => {
    const { store, deps } = setup(); seedHeld(store); seedPendingPayment(store);
    const r = await callback(deps, event(), sign(event(), 'wrong'));
    assert.deepEqual(r, { http: 401, result: 'bad_signature' });
    assert.equal(store.read('bookings/bk1')!.status, 'paymentPending');
    assert.equal(store.read('payments/bk1')!.status, 'pending');
  });
  test('a malformed payload is rejected with 400', async () => {
    const { store, deps } = setup(); seedHeld(store); seedPendingPayment(store);
    for (const bad of ['not json', '{}', event({ status: 'refunded' }), event({ amountPiasters: 1.5 }), event({ amountPiasters: -1 }), event({ bookingId: 'a/b' }), event({ eventId: '' })]) {
      assert.equal((await callback(deps, bad)).http, 400, bad);
    }
    assert.equal(store.read('bookings/bk1')!.status, 'paymentPending');
  });
  test('the same gateway event is processed once', async () => {
    const { store, deps } = setup(); seedHeld(store); seedPendingPayment(store);
    await callback(deps, event());
    const second = await callback(deps, event());
    assert.deepEqual(second, { http: 200, result: 'duplicate' });
    assert.equal(auditActions(store).length, 1);
  });
  test('a different event for an already confirmed booking changes nothing', async () => {
    const { store, deps } = setup(); seedHeld(store); seedPendingPayment(store);
    await callback(deps, event());
    const r = await callback(deps, event({ eventId: 'ev2' }));
    assert.deepEqual(r, { http: 200, result: 'already_confirmed' });
    assert.equal(store.read('bookings/bk1')!.status, 'confirmed');
  });
  test('a wrong amount or reference never confirms, and the event is recorded', async () => {
    const { store, deps } = setup(); seedHeld(store); seedPendingPayment(store);
    assert.equal((await callback(deps, event({ amountPiasters: 100 }))).result, 'amount_mismatch');
    assert.equal((await callback(deps, event({ eventId: 'ev2', reference: 'other' }))).result, 'amount_mismatch');
    assert.equal(store.read('bookings/bk1')!.status, 'paymentPending');
    assert.equal(store.read('payments/bk1')!.status, 'pending');
    assert.equal(store.read('slots/slot-bk1')!.status, 'held');
    assert.ok(store.read('payment_events/ev1'));
    assert.deepEqual(auditActions(store), ['payment_rejected', 'payment_rejected']);
  });
  test('a callback for a payment the server never created returns 409 and is not recorded (so the gateway retries)', async () => {
    const { store, deps } = setup(); seedHeld(store);
    const r = await callback(deps, event());
    assert.deepEqual(r, { http: 409, result: 'payment_not_recorded' });
    assert.equal(store.read('payment_events/ev1'), undefined);
  });
  test('a failed event marks the payment failed and keeps the booking waiting; a later paid retry confirms', async () => {
    const { store, deps } = setup(); seedHeld(store); seedPendingPayment(store);
    assert.equal((await callback(deps, event({ eventId: 'f1', status: 'failed' }))).result, 'failed_recorded');
    assert.equal(store.read('payments/bk1')!.status, 'failed');
    assert.equal(store.read('bookings/bk1')!.status, 'paymentPending');
    assert.equal((await callback(deps, event({ eventId: 'p1' }))).result, 'confirmed');
    assert.equal(store.read('bookings/bk1')!.status, 'confirmed');
  });
  test('a failed event after a paid one does not undo the payment', async () => {
    const { store, deps } = setup(); seedHeld(store); seedPendingPayment(store);
    await callback(deps, event());
    await callback(deps, event({ eventId: 'f1', status: 'failed' }));
    assert.equal(store.read('payments/bk1')!.status, 'paid');
    assert.equal(store.read('bookings/bk1')!.status, 'confirmed');
  });
  test('a payment that arrives after the hold expired opens a refund request instead of confirming', async () => {
    const { store, deps } = setup(); seedHeld(store, 'bk1', { status: 'expired' }, { status: 'free', bookingId: undefined }); seedPendingPayment(store);
    const r = await callback(deps, event());
    assert.equal(r.result, 'late_payment_refund_requested');
    assert.equal(store.read('bookings/bk1')!.status, 'expired');
    assert.equal(store.read('slots/slot-bk1')!.status, 'free');
    assert.equal(store.read('payments/bk1')!.status, 'paid');
    const refund = store.read('refund_requests/bk1')!;
    assert.equal(refund.status, 'pending');
    assert.equal(refund.patientId, 'p1');
    assert.equal(refund.amountPiasters, 50000);
  });
  test('a payment whose slot was taken by someone else opens a refund request and leaves that slot alone', async () => {
    const { store, deps } = setup(); seedHeld(store, 'bk1', {}, { bookingId: 'other' }); seedPendingPayment(store);
    assert.equal((await callback(deps, event())).result, 'late_payment_refund_requested');
    assert.equal(store.read('bookings/bk1')!.status, 'paymentPending');
    assert.deepEqual([store.read('slots/slot-bk1')!.status, store.read('slots/slot-bk1')!.bookingId], ['held', 'other']);
  });
});

describe('start online payment', () => {
  const gateway = () => {
    const calls: Array<{ idempotencyKey: string; amountPiasters: number; bookingId: string }> = [];
    const g: PaymentGateway = {
      async createPayment(a) { calls.push(a); return { reference: `ref-${calls.length}`, checkoutUrl: 'https://pay.example/x' }; },
      async refund() {},
    };
    return { g, calls };
  };
  test('uses the doctor fee, not a client amount, and an idempotency key per attempt', async () => {
    const { store, deps } = setup(); seedHeld(store);
    const { g, calls } = gateway();
    const s = await startOnlinePayment(deps, g, patient(), 'bk1');
    assert.equal(s.reference, 'ref-1');
    assert.deepEqual(calls, [{ idempotencyKey: 'booking-bk1-attempt-1', amountPiasters: 50000, bookingId: 'bk1' }]);
    const p = store.read('payments/bk1')!;
    assert.deepEqual([p.status, p.method, p.amountPiasters, p.reference, p.attempt, p.doctorId], ['pending', 'online', 50000, 'ref-1', 1, 'd1']);
    await startOnlinePayment(deps, g, patient(), 'bk1');
    assert.equal(calls[1]!.idempotencyKey, 'booking-bk1-attempt-2');
  });
  test('refuses another patient, an expired hold, a paid booking, and a doctor without a fee', async () => {
    const { store, deps } = setup(); const { g } = gateway();
    seedHeld(store);
    await assert.rejects(startOnlinePayment(deps, g, patient('p2'), 'bk1'), { code: 'permission-denied' });
    seedHeld(store, 'old', { heldAt: minutes(-6) });
    await assert.rejects(startOnlinePayment(deps, g, patient(), 'old'), { code: 'failed-precondition' });
    seedHeld(store, 'paid'); seedPendingPayment(store, 'paid', { status: 'paid' });
    await assert.rejects(startOnlinePayment(deps, g, patient(), 'paid'), { code: 'already-exists' });
    store.seed('doctors/d1', { verificationStatus: 'approved' });
    await assert.rejects(startOnlinePayment(deps, g, patient(), 'bk1'), { code: 'failed-precondition' });
    await assert.rejects(startOnlinePayment(deps, g, patient(), 'missing'), { code: 'not-found' });
  });
});

describe('record clinic payment (FR-040)', () => {
  test('a receptionist of the branch records it; repeating does nothing more', async () => {
    const { store, deps } = setup(); seedHeld(store, 'bk1', { status: 'confirmed' });
    await recordClinicPayment(deps, receptionist(), 'bk1');
    const p = store.read('payments/bk1')!;
    assert.deepEqual([p.status, p.method, p.amountPiasters, p.recordedBy], ['paid', 'clinic', 50000, 'r1']);
    await recordClinicPayment(deps, receptionist(), 'bk1');
    assert.deepEqual(auditActions(store), ['clinic_payment_recorded']);
  });
  test('refuses a receptionist of another branch, a patient, a doctor, and an unconfirmed booking', async () => {
    const { store, deps } = setup(); seedHeld(store, 'bk1', { status: 'confirmed' }); seedHeld(store, 'bk2');
    await assert.rejects(recordClinicPayment(deps, receptionist(['b2']), 'bk1'), { code: 'permission-denied' });
    await assert.rejects(recordClinicPayment(deps, patient(), 'bk1'), { code: 'permission-denied' });
    await assert.rejects(recordClinicPayment(deps, doctor(), 'bk1'), { code: 'permission-denied' });
    await assert.rejects(recordClinicPayment(deps, receptionist(), 'bk2'), { code: 'failed-precondition' });
    assert.equal(store.read('payments/bk1'), undefined);
  });
  test('an administrator may record it', async () => {
    const { store, deps } = setup(); seedHeld(store, 'bk1', { status: 'confirmed' });
    await recordClinicPayment(deps, admin(), 'bk1');
    assert.equal(store.read('payments/bk1')!.status, 'paid');
  });
  test('it replaces a failed online attempt (FR-045)', async () => {
    const { store, deps } = setup(); seedHeld(store, 'bk1', { status: 'confirmed' }); seedPendingPayment(store, 'bk1', { status: 'failed' });
    await recordClinicPayment(deps, receptionist(), 'bk1');
    assert.deepEqual([store.read('payments/bk1')!.status, store.read('payments/bk1')!.method], ['paid', 'clinic']);
  });
});
