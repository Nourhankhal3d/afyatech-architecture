import assert from 'node:assert/strict';
import { describe, test } from 'node:test';
import { confirmPayAtClinic, releaseExpiredHolds } from '../src/booking.ts';
import { auditActions, doctor, minutes, patient, receptionist, seedHeld, setup } from './helpers.ts';

describe('confirm pay at clinic (FR-041, FR-045)', () => {
  test('a patient confirms his or her own booking; the slot is booked and an unpaid clinic payment is recorded', async () => {
    const { store, deps } = setup(); seedHeld(store);
    await confirmPayAtClinic(deps, patient(), 'bk1');
    assert.equal(store.read('bookings/bk1')!.status, 'confirmed');
    assert.equal(store.read('slots/slot-bk1')!.status, 'booked');
    const p = store.read('payments/bk1')!;
    assert.deepEqual([p.method, p.status, p.amountPiasters], ['clinic', 'pending', 50000]);
    assert.deepEqual(auditActions(store), ['booking_confirmed_pay_at_clinic']);
  });
  test('repeating it is harmless', async () => {
    const { store, deps } = setup(); seedHeld(store);
    await confirmPayAtClinic(deps, patient(), 'bk1');
    await confirmPayAtClinic(deps, patient(), 'bk1');
    assert.equal(auditActions(store).length, 1);
  });
  test('refuses another patient, a doctor, and a receptionist of another branch', async () => {
    const { store, deps } = setup(); seedHeld(store);
    await assert.rejects(confirmPayAtClinic(deps, patient('p2'), 'bk1'), { code: 'permission-denied' });
    await assert.rejects(confirmPayAtClinic(deps, doctor(), 'bk1'), { code: 'permission-denied' });
    await assert.rejects(confirmPayAtClinic(deps, receptionist(['b2']), 'bk1'), { code: 'permission-denied' });
    assert.equal(store.read('bookings/bk1')!.status, 'paymentPending');
  });
  test('a receptionist of the branch may confirm for a patient', async () => {
    const { store, deps } = setup(); seedHeld(store);
    await confirmPayAtClinic(deps, receptionist(), 'bk1');
    assert.equal(store.read('bookings/bk1')!.status, 'confirmed');
  });
  test('refuses an expired hold, a cancelled booking, an online-only doctor, a missing fee and a lost slot', async () => {
    const { store, deps } = setup();
    seedHeld(store, 'old', { heldAt: minutes(-6) });
    await assert.rejects(confirmPayAtClinic(deps, patient(), 'old'), { code: 'failed-precondition' });
    seedHeld(store, 'gone', { status: 'cancelled' });
    await assert.rejects(confirmPayAtClinic(deps, patient(), 'gone'), { code: 'failed-precondition' });
    seedHeld(store, 'bk1', {}, { bookingId: 'other' });
    await assert.rejects(confirmPayAtClinic(deps, patient(), 'bk1'), { code: 'failed-precondition' });
    store.seed('doctors/d1', { consultationFeePiasters: 50000, paymentPolicy: 'online_only' });
    seedHeld(store, 'bk3');
    await assert.rejects(confirmPayAtClinic(deps, patient(), 'bk3'), { code: 'failed-precondition' });
    store.seed('doctors/d1', {});
    await assert.rejects(confirmPayAtClinic(deps, patient(), 'bk3'), { code: 'failed-precondition' });
    await assert.rejects(confirmPayAtClinic(deps, patient(), 'nope'), { code: 'not-found' });
  });
});

describe('release expired holds (REL-2)', () => {
  test('expires a hold older than 5 minutes and frees its slot', async () => {
    const { store, deps } = setup(); seedHeld(store, 'bk1', { heldAt: minutes(-6) });
    assert.equal(await releaseExpiredHolds(deps), 1);
    assert.equal(store.read('bookings/bk1')!.status, 'expired');
    const slot = store.read('slots/slot-bk1')!;
    assert.deepEqual([slot.status, 'bookingId' in slot], ['free', false]);
    assert.deepEqual(auditActions(store), ['hold_expired']);
  });
  test('the 5-minute boundary: exactly 5 minutes is expired, 4 minutes 59 seconds is not', async () => {
    const { store, deps } = setup();
    seedHeld(store, 'edge', { heldAt: minutes(-5) });
    seedHeld(store, 'fresh', { heldAt: new Date(minutes(-5).getTime() + 1000) });
    assert.equal(await releaseExpiredHolds(deps), 1);
    assert.equal(store.read('bookings/edge')!.status, 'expired');
    assert.equal(store.read('bookings/fresh')!.status, 'paymentPending');
  });
  test('leaves confirmed, cancelled and active bookings alone', async () => {
    const { store, deps } = setup();
    seedHeld(store, 'a', { status: 'confirmed', heldAt: minutes(-60) }, { status: 'booked' });
    seedHeld(store, 'b', { status: 'cancelled', heldAt: minutes(-60) }, { status: 'free' });
    seedHeld(store, 'c', { heldAt: minutes(-1) });
    assert.equal(await releaseExpiredHolds(deps), 0);
    assert.equal(store.read('slots/slot-a')!.status, 'booked');
  });
  test('does not free a slot that another booking now holds', async () => {
    const { store, deps } = setup(); seedHeld(store, 'bk1', { heldAt: minutes(-6) }, { bookingId: 'other' });
    assert.equal(await releaseExpiredHolds(deps), 1);
    assert.deepEqual([store.read('slots/slot-bk1')!.status, store.read('slots/slot-bk1')!.bookingId], ['held', 'other']);
  });
  test('releases several holds and is idempotent when run again', async () => {
    const { store, deps } = setup();
    for (const id of ['a', 'b', 'c']) seedHeld(store, id, { heldAt: minutes(-10) });
    assert.equal(await releaseExpiredHolds(deps), 3);
    assert.equal(await releaseExpiredHolds(deps), 0);
  });
  test('a reception booking stuck between hold and confirm is released too', async () => {
    const { store, deps } = setup(); seedHeld(store, 'bk1', { source: 'reception', heldAt: minutes(-6) });
    assert.equal(await releaseExpiredHolds(deps), 1);
  });
  test('a failed commit leaves both the booking and the slot unchanged', async () => {
    const { store, deps } = setup(); seedHeld(store, 'bk1', { heldAt: minutes(-6) });
    store.failNextCommit = true;
    await assert.rejects(releaseExpiredHolds(deps));
    assert.equal(store.read('bookings/bk1')!.status, 'paymentPending');
    assert.equal(store.read('slots/slot-bk1')!.status, 'held');
  });
});
