import assert from 'node:assert/strict';
import { describe, test } from 'node:test';
import { dailyReport } from '../src/report.ts';
import { provisionReceptionist } from '../src/staff.ts';
import type { AuthAdmin } from '../src/staff.ts';
import { admin, auditActions, doctor, minutes, patient, receptionist, setup } from './helpers.ts';

const fakeAuth = () => {
  const claims: Record<string, unknown> = {};
  const a: AuthAdmin = {
    async getUserByEmail(e) { return e === 'rec@x.com' ? { uid: 'u9' } : undefined; },
    async setCustomClaims(uid, c) { claims[uid] = c; },
  };
  return { a, claims };
};

describe('provision receptionist (SEC-1, FR-116)', () => {
  test('an administrator provisions a receptionist for existing branches, with claims and audit', async () => {
    const { store, deps } = setup(); store.seed('branches/b1', {}); store.seed('branches/b2', {});
    const { a, claims } = fakeAuth();
    assert.deepEqual(await provisionReceptionist(deps, a, admin(), 'rec@x.com', ['b1', 'b2', 'b1']), { uid: 'u9' });
    const u = store.read('users/u9')!;
    assert.deepEqual([u.role, u.branchIds, u.provisionedBy], ['receptionist', ['b1', 'b2'], 'a1']);
    assert.deepEqual(claims.u9, { role: 'receptionist', branchIds: ['b1', 'b2'] });
    assert.deepEqual(auditActions(store), ['receptionist_provisioned']);
  });
  test('only an administrator may provision', async () => {
    const { store, deps } = setup(); store.seed('branches/b1', {}); const { a } = fakeAuth();
    for (const who of [patient(), doctor(), receptionist()]) {
      await assert.rejects(provisionReceptionist(deps, a, who, 'rec@x.com', ['b1']), { code: 'permission-denied' });
    }
    assert.equal(store.read('users/u9'), undefined);
  });
  test('rejects bad input, unknown accounts and branches, and never changes another role', async () => {
    const { store, deps } = setup(); store.seed('branches/b1', {}); const { a, claims } = fakeAuth();
    await assert.rejects(provisionReceptionist(deps, a, admin(), 'nope', ['b1']), { code: 'invalid-argument' });
    await assert.rejects(provisionReceptionist(deps, a, admin(), 'rec@x.com', []), { code: 'invalid-argument' });
    await assert.rejects(provisionReceptionist(deps, a, admin(), 'rec@x.com', ['a/b']), { code: 'invalid-argument' });
    await assert.rejects(provisionReceptionist(deps, a, admin(), 'other@x.com', ['b1']), { code: 'not-found' });
    await assert.rejects(provisionReceptionist(deps, a, admin(), 'rec@x.com', ['ghost']), { code: 'not-found' });
    store.seed('users/u9', { role: 'Patient' });
    await assert.rejects(provisionReceptionist(deps, a, admin(), 'rec@x.com', ['b1']), { code: 'failed-precondition' });
    assert.equal(store.read('users/u9')!.role, 'Patient');
    assert.deepEqual(claims, {});
  });
  test('re-provisioning an existing receptionist updates the branches', async () => {
    const { store, deps } = setup(); store.seed('branches/b1', {}); store.seed('branches/b2', {}); store.seed('users/u9', { role: 'receptionist', branchIds: ['b1'] });
    await provisionReceptionist(deps, fakeAuth().a, admin(), 'rec@x.com', ['b2']);
    assert.deepEqual(store.read('users/u9')!.branchIds, ['b2']);
  });
});

describe('daily report scope (FR-115, FR-116)', () => {
  const seed = (store: ReturnType<typeof setup>['store']) => {
    const day = '2026-12-07';
    const at = new Date('2026-12-07T08:00:00Z'); // 10:00 Cairo
    const other = new Date('2026-12-08T08:00:00Z');
    store.seed('bookings/1', { doctorId: 'd1', branchId: 'b1', slotStart: at });
    store.seed('bookings/2', { doctorId: 'd2', branchId: 'b1', slotStart: at });
    store.seed('bookings/3', { doctorId: 'd1', branchId: 'b2', slotStart: at });
    store.seed('bookings/4', { doctorId: 'd1', branchId: 'b1', slotStart: other });
    store.seed('payments/1', { doctorId: 'd1', branchId: 'b1', status: 'paid', paidAt: at });
    store.seed('payments/2', { doctorId: 'd2', branchId: 'b1', status: 'paid', paidAt: at });
    store.seed('payments/3', { doctorId: 'd1', branchId: 'b1', status: 'pending', paidAt: at });
    store.seed('queue_entries/1', { queueId: 'd1_b1', branchId: 'b1', status: 'done', checkedInAt: at });
    store.seed('queue_entries/2', { queueId: 'd2_b1', branchId: 'b1', status: 'done', checkedInAt: at });
    store.seed('queue_entries/3', { queueId: 'd1_b1', branchId: 'b1', status: 'waiting', checkedInAt: at });
    return day;
  };
  test('a doctor sees only his or her own figures', async () => {
    const { store, deps } = setup(); const day = seed(store);
    assert.deepEqual(await dailyReport(deps, doctor('d1'), { day, branchIds: ['b1'] }), { bookings: 1, attendance: 1, payments: 1 });
    assert.deepEqual(await dailyReport(deps, doctor('d2'), { day, branchIds: ['b1'] }), { bookings: 1, attendance: 1, payments: 1 });
    assert.deepEqual(await dailyReport(deps, doctor('d1'), { day, branchIds: ['b1', 'b2'] }), { bookings: 2, attendance: 1, payments: 1 });
  });
  test('a receptionist sees the whole branch, and only branches of his or her own', async () => {
    const { store, deps } = setup(); const day = seed(store);
    assert.deepEqual(await dailyReport(deps, receptionist(['b1']), { day, branchIds: ['b1'] }), { bookings: 2, attendance: 2, payments: 2 });
    await assert.rejects(dailyReport(deps, receptionist(['b1']), { day, branchIds: ['b2'] }), { code: 'permission-denied' });
    await assert.rejects(dailyReport(deps, receptionist(['b1']), { day, branchIds: ['b1', 'b2'] }), { code: 'permission-denied' });
  });
  test('an administrator may ask for any branch; a patient may not ask at all', async () => {
    const { store, deps } = setup(); const day = seed(store);
    assert.equal((await dailyReport(deps, admin(), { day, branchIds: ['b1', 'b2'] })).bookings, 3);
    await assert.rejects(dailyReport(deps, patient(), { day, branchIds: ['b1'] }), { code: 'permission-denied' });
  });
  test('the day follows the requested time zone and the input is validated', async () => {
    const { store, deps } = setup(); seed(store);
    // 22:30 UTC on the 6th is 00:30 on the 7th in Cairo (UTC+2)
    store.seed('bookings/late', { doctorId: 'd1', branchId: 'b1', slotStart: new Date('2026-12-06T22:30:00Z') });
    assert.equal((await dailyReport(deps, admin(), { day: '2026-12-07', branchIds: ['b1'] })).bookings, 3);
    assert.equal((await dailyReport(deps, admin(), { day: '2026-12-07', branchIds: ['b1'], utcOffsetMinutes: 0 })).bookings, 2);
    for (const bad of [{ day: '07/12/2026', branchIds: ['b1'] }, { day: '2026-12-07', branchIds: [] }]) {
      await assert.rejects(dailyReport(deps, admin(), bad), { code: 'invalid-argument' });
    }
  });
});
