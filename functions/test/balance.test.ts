import assert from 'node:assert/strict';
import { describe, test } from 'node:test';
import { payWithBalance } from '../src/balance.ts';
import { creditOnCancellation } from '../src/refunds.ts';
import { auditActions, doctor, minutes, patient, receptionist, seedHeld, seedPendingPayment, setup } from './helpers.ts';

const bal = (store: ReturnType<typeof setup>['store'], uid = 'p1') => store.docs.get(`account_balances/${uid}`)?.amountPiasters;

describe('pay with balance (FR-053)', () => {
  test('deducts the doctor fee, marks the payment paid and confirms the booking and slot together', async () => {
    const { store, deps } = setup(); seedHeld(store); store.seed('account_balances/p1', { amountPiasters: 80000 });
    const r = await payWithBalance(deps, patient(), 'bk1');
    assert.deepEqual(r, { status: 'paid', balancePiasters: 30000 });
    assert.equal(bal(store), 30000);
    assert.equal(store.docs.get('bookings/bk1')?.status, 'confirmed');
    assert.equal(store.docs.get('slots/slot-bk1')?.status, 'booked');
    const p = store.docs.get('payments/bk1');
    assert.equal(p?.status, 'paid'); assert.equal(p?.method, 'balance'); assert.equal(p?.amountPiasters, 50000);
    assert.deepEqual(auditActions(store), ['balance_payment']);
  });

  test('an exact balance leaves zero', async () => {
    const { store, deps } = setup(); seedHeld(store); store.seed('account_balances/p1', { amountPiasters: 50000 });
    await payWithBalance(deps, patient(), 'bk1');
    assert.equal(bal(store), 0);
  });

  test('a balance below the fee, or no balance document, changes nothing', async () => {
    for (const seed of [{ amountPiasters: 49999 }, undefined]) {
      const { store, deps } = setup(); seedHeld(store);
      if (seed) store.seed('account_balances/p1', seed);
      await assert.rejects(payWithBalance(deps, patient(), 'bk1'), { code: 'failed-precondition' });
      assert.equal(store.docs.get('bookings/bk1')?.status, 'paymentPending');
      assert.equal(store.docs.get('slots/slot-bk1')?.status, 'held');
      assert.equal(store.docs.has('payments/bk1'), false);
      assert.equal(bal(store), seed?.amountPiasters);
    }
  });

  test('a malformed balance counts as zero', async () => {
    const { store, deps } = setup(); seedHeld(store); store.seed('account_balances/p1', { amountPiasters: '99999999' });
    await assert.rejects(payWithBalance(deps, patient(), 'bk1'), { code: 'failed-precondition' });
  });

  test('the fee comes from the doctor, not the request; a missing fee is refused', async () => {
    const { store, deps } = setup(); seedHeld(store); store.seed('account_balances/p1', { amountPiasters: 100000 });
    store.seed('doctors/d1', { verificationStatus: 'approved' });
    await assert.rejects(payWithBalance(deps, patient(), 'bk1'), { code: 'failed-precondition' });
    assert.equal(bal(store), 100000);
  });

  test('only the booking patient may pay: another patient, doctor, receptionist are refused', async () => {
    for (const actor of [patient('p2'), doctor(), receptionist()]) {
      const { store, deps } = setup(); seedHeld(store); store.seed('account_balances/p1', { amountPiasters: 80000 });
      store.seed('account_balances/p2', { amountPiasters: 80000 });
      await assert.rejects(payWithBalance(deps, actor, 'bk1'), { code: 'permission-denied' });
      assert.equal(bal(store), 80000); assert.equal(bal(store, 'p2'), 80000);
      assert.equal(store.docs.get('bookings/bk1')?.status, 'paymentPending');
    }
  });

  test('an unknown booking is not-found', async () => {
    const { deps } = setup();
    await assert.rejects(payWithBalance(deps, patient(), 'nope'), { code: 'not-found' });
  });

  test('an expired hold, an expired/cancelled/confirmed-unpaid booking, or a lost slot is refused', async () => {
    const cases: Array<[string, Record<string, unknown>, Record<string, unknown>]> = [
      ['hold older than 5 minutes', { heldAt: minutes(-6) }, {}],
      ['expired', { status: 'expired' }, {}],
      ['cancelled', { status: 'cancelled' }, {}],
      ['confirmed without balance payment', { status: 'confirmed' }, {}],
      ['slot held by another booking', {}, { bookingId: 'other' }],
      ['slot not held', {}, { status: 'free' }],
    ];
    for (const [name, b, s] of cases) {
      const { store, deps } = setup(); seedHeld(store, 'bk1', b, s); store.seed('account_balances/p1', { amountPiasters: 80000 });
      await assert.rejects(payWithBalance(deps, patient(), 'bk1'), { code: 'failed-precondition' }, name);
      assert.equal(bal(store), 80000, name);
    }
  });

  test('a repeated call deducts only once', async () => {
    const { store, deps } = setup(); seedHeld(store); store.seed('account_balances/p1', { amountPiasters: 120000 });
    await payWithBalance(deps, patient(), 'bk1');
    const again = await payWithBalance(deps, patient(), 'bk1');
    assert.deepEqual(again, { status: 'already_paid', balancePiasters: 70000 });
    assert.equal(bal(store), 70000);
    assert.deepEqual(auditActions(store), ['balance_payment']);
  });

  test('two simultaneous calls deduct once', async () => {
    const { store, deps } = setup(); seedHeld(store); store.seed('account_balances/p1', { amountPiasters: 120000 });
    const results = await Promise.allSettled([payWithBalance(deps, patient(), 'bk1'), payWithBalance(deps, patient(), 'bk1')]);
    assert.ok(results.every((r) => r.status === 'fulfilled' || r.status === 'rejected'));
    assert.equal(bal(store), 70000);
  });

  test('refused when the booking is already paid another way', async () => {
    const { store, deps } = setup(); seedHeld(store, 'bk1', { status: 'confirmed' }, { status: 'booked' });
    seedPendingPayment(store, 'bk1', { status: 'paid' }); store.seed('account_balances/p1', { amountPiasters: 80000 });
    await assert.rejects(payWithBalance(deps, patient(), 'bk1'), { code: 'already-exists' });
    assert.equal(bal(store), 80000);
  });

  test('refused while an online checkout is pending, allowed after it failed', async () => {
    const a = setup(); seedHeld(a.store); seedPendingPayment(a.store); a.store.seed('account_balances/p1', { amountPiasters: 80000 });
    await assert.rejects(payWithBalance(a.deps, patient(), 'bk1'), { code: 'failed-precondition' });
    assert.equal(bal(a.store), 80000);
    const b = setup(); seedHeld(b.store); seedPendingPayment(b.store, 'bk1', { status: 'failed' }); b.store.seed('account_balances/p1', { amountPiasters: 80000 });
    await payWithBalance(b.deps, patient(), 'bk1');
    assert.equal(b.store.docs.get('payments/bk1')?.method, 'balance');
  });

  test('a balance-paid booking that is later cancelled is not auto-credited (FR-050 covers online fees only)', async () => {
    const { store, deps } = setup(); seedHeld(store); store.seed('account_balances/p1', { amountPiasters: 50000 });
    await payWithBalance(deps, patient(), 'bk1');
    store.docs.set('bookings/bk1', { ...store.docs.get('bookings/bk1')!, status: 'cancelled' });
    assert.equal(await creditOnCancellation(deps, 'bk1'), 'skipped');
    assert.equal(bal(store), 0);
  });
});
