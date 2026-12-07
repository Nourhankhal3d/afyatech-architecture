// Defect reproductions found during exploratory testing (not part of `npm test`).
// Every test states the CORRECT behaviour. A failing test = a confirmed defect.
// Run: node --test "defects/*.test.ts"
import assert from 'node:assert/strict';
import { describe, test } from 'node:test';
import { confirmPayAtClinic } from '../src/booking.ts';
import { handlePaymentCallback, startOnlinePayment } from '../src/payments.ts';
import { payWithBalance } from '../test/../src/balance.ts';
import { creditOnCancellation } from '../src/refunds.ts';
import { dailyReport } from '../src/report.ts';
import type { PaymentGateway } from '../src/gateway.ts';
import { admin, doctor, event, minutes, patient, receptionist, seedHeld, seedPendingPayment, setup, sign, SECRET } from '../test/helpers.ts';

const failingGateway: PaymentGateway = {
  createPayment: async () => { throw new Error('gateway timeout'); },
  refund: async () => { throw new Error('unused'); },
};

describe('BE-01 balance-paid booking cancelled in time', () => {
  test('the fee paid from the balance goes back to the balance', async () => {
    const { store, deps } = setup();
    seedHeld(store, 'bk1', { status: 'cancelled', slotStart: minutes(60 * 72) });
    store.seed('payments/bk1', { bookingId: 'bk1', doctorId: 'd1', branchId: 'b1', amountPiasters: 50000, method: 'balance', status: 'paid' });
    store.seed('account_balances/p1', { amountPiasters: 0 });
    const r = await creditOnCancellation(deps, 'bk1');
    assert.equal(r, 'credited');
    assert.equal(store.read('account_balances/p1')!.amountPiasters, 50000);
  });
});

describe('BE-02 gateway failure while starting an online payment', () => {
  test('the patient can still pay from the balance afterwards', async () => {
    const { store, deps } = setup();
    seedHeld(store);
    store.seed('account_balances/p1', { amountPiasters: 100000 });
    await assert.rejects(startOnlinePayment(deps, failingGateway, patient(), 'bk1'));
    const r = await payWithBalance(deps, patient(), 'bk1');
    assert.equal(r.status, 'paid');
  });
});

describe('BE-03 online checkout started, then "pay at the clinic" chosen, then the gateway confirms', () => {
  test('the payment record still says it was paid online (so it can be refunded)', async () => {
    const { store, deps } = setup();
    seedHeld(store);
    seedPendingPayment(store); // online, pending, reference ref-1
    await confirmPayAtClinic(deps, patient(), 'bk1');
    const body = event();
    await handlePaymentCallback(deps, SECRET, body, sign(body));
    const p = store.read('payments/bk1')!;
    assert.equal(p.status, 'paid');
    assert.equal(p.method, 'online');
  });
});

describe('BE-04 daily report', () => {
  test('cancelled and expired bookings are not counted as bookings of the day', async () => {
    const { store, deps } = setup();
    const day = minutes(60 * 2); // same day as NOW (2026-12-07 12:00 UTC)
    store.seed('bookings/a', { branchId: 'b1', doctorId: 'd1', slotStart: day, status: 'confirmed' });
    store.seed('bookings/b', { branchId: 'b1', doctorId: 'd1', slotStart: day, status: 'cancelled' });
    store.seed('bookings/c', { branchId: 'b1', doctorId: 'd1', slotStart: day, status: 'expired' });
    const r = await dailyReport(deps, admin(), { day: '2026-12-07', branchIds: ['b1'] });
    assert.equal(r.bookings, 1);
  });
});

// keep helper imports used
void doctor; void receptionist;
