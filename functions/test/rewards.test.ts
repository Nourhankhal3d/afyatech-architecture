import assert from 'node:assert/strict';
import { describe, test } from 'node:test';
import { awardBookingPoints, BOOKING_POINTS } from '../src/rewards.ts';
import { seedHeld, setup } from './helpers.ts';

describe('booking rewards points (Phase 3, Flow 3 and 8)', () => {
  test('a confirmed booking adds the points and a notification once', async () => {
    const { store, deps } = setup();
    seedHeld(store, 'bk1', { status: 'confirmed' });
    store.seed('users/p1', { role: 'patient', rewardPoints: 100 });
    assert.equal(await awardBookingPoints(deps, 'bk1'), 'awarded');
    assert.equal(store.read('users/p1')!.rewardPoints, 100 + BOOKING_POINTS);
    const n = store.read('notifications/bk1_confirmed')!;
    assert.equal(n.userId, 'p1');
    assert.equal(n.type, 'appointment_confirmed');
    assert.equal(n.read, false);
    assert.notEqual(store.read('bookings/bk1')!.pointsAwardedAt, undefined);
  });

  test('repeating it (trigger retry) adds nothing more', async () => {
    const { store, deps } = setup();
    seedHeld(store, 'bk1', { status: 'confirmed' });
    store.seed('users/p1', { role: 'patient' });
    await awardBookingPoints(deps, 'bk1');
    assert.equal(await awardBookingPoints(deps, 'bk1'), 'skipped');
    assert.equal(store.read('users/p1')!.rewardPoints, BOOKING_POINTS);
  });

  test('a user without points starts from zero; a malformed value counts as zero', async () => {
    const { store, deps } = setup();
    seedHeld(store, 'bk1', { status: 'confirmed' });
    seedHeld(store, 'bk2', { status: 'confirmed', patientId: 'p2' });
    store.seed('users/p1', { role: 'patient' });
    store.seed('users/p2', { role: 'patient', rewardPoints: 'many' });
    await awardBookingPoints(deps, 'bk1');
    await awardBookingPoints(deps, 'bk2');
    assert.equal(store.read('users/p1')!.rewardPoints, BOOKING_POINTS);
    assert.equal(store.read('users/p2')!.rewardPoints, BOOKING_POINTS);
  });

  test('nothing for an unconfirmed, cancelled or missing booking, or a missing user', async () => {
    const { store, deps } = setup();
    seedHeld(store, 'bk1'); // paymentPending
    seedHeld(store, 'bk2', { status: 'cancelled' });
    seedHeld(store, 'bk3', { status: 'confirmed', patientId: 'nobody' });
    store.seed('users/p1', { role: 'patient' });
    assert.equal(await awardBookingPoints(deps, 'bk1'), 'skipped');
    assert.equal(await awardBookingPoints(deps, 'bk2'), 'skipped');
    assert.equal(await awardBookingPoints(deps, 'bk3'), 'skipped');
    assert.equal(await awardBookingPoints(deps, 'missing'), 'skipped');
    assert.equal(store.read('users/p1')!.rewardPoints, undefined);
    assert.equal(store.read('notifications/bk1_confirmed'), undefined);
  });
});
