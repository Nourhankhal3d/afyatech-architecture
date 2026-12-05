import assert from 'node:assert/strict';
import { describe, test } from 'node:test';
import type { PaymentGateway } from '../src/gateway.ts';
import { auditVerificationChange, revokeGrantOnVisitCompleted } from '../src/grants.ts';
import { markNoShows, rejoinLatePatient } from '../src/queue.ts';
import { creditOnCancellation, processRefund } from '../src/refunds.ts';
import { admin, auditActions, doctor, minutes, patient, receptionist, seedHeld, seedPendingPayment, setup } from './helpers.ts';

describe('credit on cancellation (FR-050)', () => {
  const paidCancelled = (store: ReturnType<typeof setup>['store'], o = {}) => {
    seedHeld(store, 'bk1', { status: 'cancelled', slotStart: minutes(60 * 48), ...o }, { status: 'free' });
    seedPendingPayment(store, 'bk1', { status: 'paid' });
  };
  test('credits the balance when cancelled 24 hours or more before the slot', async () => {
    const { store, deps } = setup(); paidCancelled(store);
    store.seed('account_balances/p1', { amountPiasters: 1000 });
    assert.equal(await creditOnCancellation(deps, 'bk1'), 'credited');
    assert.equal(store.read('account_balances/p1')!.amountPiasters, 51000);
    assert.ok(store.read('payments/bk1')!.creditedAt);
    assert.deepEqual(auditActions(store), ['balance_credited']);
  });
  test('creates the balance document when there is none, and credits only once', async () => {
    const { store, deps } = setup(); paidCancelled(store);
    await creditOnCancellation(deps, 'bk1');
    assert.equal(await creditOnCancellation(deps, 'bk1'), 'skipped');
    assert.equal(store.read('account_balances/p1')!.amountPiasters, 50000);
  });
  test('exactly 24 hours is eligible, one minute less is not', async () => {
    const a = setup(); paidCancelled(a.store, { slotStart: minutes(24 * 60) });
    assert.equal(await creditOnCancellation(a.deps, 'bk1'), 'credited');
    const b = setup(); paidCancelled(b.store, { slotStart: minutes(24 * 60 - 1) });
    assert.equal(await creditOnCancellation(b.deps, 'bk1'), 'skipped');
    assert.equal(b.store.read('account_balances/p1'), undefined);
  });
  test('the doctor can define a different window (FR-049)', async () => {
    const { store, deps } = setup(); paidCancelled(store, { slotStart: minutes(60 * 3) });
    store.seed('doctors/d1', { consultationFeePiasters: 50000, cancellationHours: 2 });
    assert.equal(await creditOnCancellation(deps, 'bk1'), 'credited');
  });
  test('does nothing for an unpaid, clinic-paid, not-cancelled or already refunding booking', async () => {
    const a = setup(); seedHeld(a.store, 'bk1', { status: 'cancelled' }); seedPendingPayment(a.store, 'bk1', { status: 'pending' });
    assert.equal(await creditOnCancellation(a.deps, 'bk1'), 'skipped');
    const b = setup(); paidCancelled(b.store); b.store.seed('payments/bk1', { ...b.store.read('payments/bk1')!, method: 'clinic' });
    assert.equal(await creditOnCancellation(b.deps, 'bk1'), 'skipped');
    const c = setup(); paidCancelled(c.store, { status: 'confirmed' });
    assert.equal(await creditOnCancellation(c.deps, 'bk1'), 'skipped');
    const d = setup(); paidCancelled(d.store); d.store.seed('refund_requests/bk1', { status: 'pending' });
    assert.equal(await creditOnCancellation(d.deps, 'bk1'), 'skipped');
  });
});

describe('process refund (FR-055)', () => {
  const seedRefund = (store: ReturnType<typeof setup>['store'], o = {}) => {
    seedHeld(store, 'bk1', { status: 'cancelled' }, { status: 'free' });
    seedPendingPayment(store, 'bk1', { status: 'paid' });
    store.seed('refund_requests/bk1', { paymentId: 'bk1', patientId: 'p1', amountPiasters: 50000, status: 'pending', ...o });
  };
  const gw = (fail = false) => {
    const calls: unknown[] = [];
    const g: PaymentGateway = {
      async createPayment() { throw new Error('unused'); },
      async refund(a) { calls.push(a); if (fail) throw new Error('gateway down'); },
    };
    return { g, calls };
  };
  test('an administrator refunds through the gateway with an idempotency key and the records are updated', async () => {
    const { store, deps } = setup(); seedRefund(store); const { g, calls } = gw();
    await processRefund(deps, g, admin(), 'bk1');
    assert.deepEqual(calls, [{ paymentReference: 'ref-1', amountPiasters: 50000, idempotencyKey: 'refund-bk1' }]);
    assert.deepEqual([store.read('refund_requests/bk1')!.status, store.read('payments/bk1')!.status], ['processed', 'refunded']);
    assert.deepEqual(auditActions(store), ['refund_started', 'refund_processed']);
  });
  test('processing twice calls the gateway once', async () => {
    const { store, deps } = setup(); seedRefund(store); const { g, calls } = gw();
    await processRefund(deps, g, admin(), 'bk1');
    await processRefund(deps, g, admin(), 'bk1');
    assert.equal(calls.length, 1);
  });
  test('only an administrator may process', async () => {
    const { store, deps } = setup(); seedRefund(store); const { g, calls } = gw();
    for (const a of [patient(), receptionist(), doctor()]) await assert.rejects(processRefund(deps, g, a, 'bk1'), { code: 'permission-denied' });
    assert.equal(calls.length, 0);
    assert.equal(store.read('refund_requests/bk1')!.status, 'pending');
  });
  test('a gateway failure returns the request to pending so it can be retried', async () => {
    const { store, deps } = setup(); seedRefund(store);
    await assert.rejects(processRefund(deps, gw(true).g, admin(), 'bk1'), { code: 'unavailable' });
    const r = store.read('refund_requests/bk1')!;
    assert.deepEqual([r.status, r.lastError], ['pending', 'gateway down']);
    assert.equal(store.read('payments/bk1')!.status, 'paid');
    await processRefund(deps, gw().g, admin(), 'bk1');
    assert.equal(store.read('refund_requests/bk1')!.status, 'processed');
  });
  test('refuses an unpaid payment, a clinic payment, an amount above the payment, a credited fee, and a missing request', async () => {
    const { g } = gw();
    const a = setup(); seedRefund(a.store); a.store.seed('payments/bk1', { ...a.store.read('payments/bk1')!, status: 'pending' });
    await assert.rejects(processRefund(a.deps, g, admin(), 'bk1'), { code: 'failed-precondition' });
    const b = setup(); seedRefund(b.store); b.store.seed('payments/bk1', { ...b.store.read('payments/bk1')!, method: 'clinic' });
    await assert.rejects(processRefund(b.deps, g, admin(), 'bk1'), { code: 'failed-precondition' });
    const c = setup(); seedRefund(c.store, { amountPiasters: 50001 });
    await assert.rejects(processRefund(c.deps, g, admin(), 'bk1'), { code: 'failed-precondition' });
    const d = setup(); seedRefund(d.store); d.store.seed('payments/bk1', { ...d.store.read('payments/bk1')!, creditedAt: new Date() });
    await assert.rejects(processRefund(d.deps, g, admin(), 'bk1'), { code: 'failed-precondition' });
    await assert.rejects(processRefund(setup().deps, g, admin(), 'nope'), { code: 'not-found' });
  });
});

describe('queue no-show and rejoin (FR-091, FR-086 to FR-088)', () => {
  const entry = (o = {}) => ({ queueId: 'd1_b1', branchId: 'b1', patientId: 'p1', queueType: 'regular', status: 'called', checkedInAt: minutes(-60), calledAt: minutes(-20), ...o });
  test('marks a called patient as no-show after 15 minutes, not before', async () => {
    const { store, deps } = setup();
    store.seed('queue_entries/old', entry({ calledAt: minutes(-15) }));
    store.seed('queue_entries/new', entry({ calledAt: minutes(-14) }));
    store.seed('queue_entries/waiting', entry({ status: 'waiting', calledAt: null }));
    store.seed('queue_entries/done', entry({ status: 'done' }));
    assert.equal(await markNoShows(deps), 1);
    assert.equal(store.read('queue_entries/old')!.status, 'noShow');
    for (const id of ['new', 'waiting', 'done']) assert.notEqual(store.read(`queue_entries/${id}`)!.status, 'noShow');
    assert.deepEqual(auditActions(store), ['no_show_marked']);
    assert.equal(await markNoShows(deps), 0);
  });
  test('a late patient who is present rejoins at the end of the regular queue with a server time', async () => {
    const { store, deps } = setup(); store.seed('queue_entries/e1', entry({ status: 'late', queueType: 'priority' }));
    await rejoinLatePatient(deps, receptionist(), 'e1', true);
    const e = store.read('queue_entries/e1')!;
    assert.deepEqual([e.status, e.queueType, e.calledAt], ['waiting', 'regular', null]);
    assert.equal((e.checkedInAt as Date).getTime(), deps.now().getTime());
  });
  test('rejoin needs presence, a late entry, and a receptionist of the branch', async () => {
    const { store, deps } = setup(); store.seed('queue_entries/e1', entry({ status: 'late' })); store.seed('queue_entries/e2', entry());
    await assert.rejects(rejoinLatePatient(deps, receptionist(), 'e1', false), { code: 'failed-precondition' });
    await assert.rejects(rejoinLatePatient(deps, receptionist(), 'e2', true), { code: 'failed-precondition' });
    await assert.rejects(rejoinLatePatient(deps, receptionist(['b2']), 'e1', true), { code: 'permission-denied' });
    await assert.rejects(rejoinLatePatient(deps, patient(), 'e1', true), { code: 'permission-denied' });
    await assert.rejects(rejoinLatePatient(deps, receptionist(), 'nope', true), { code: 'not-found' });
    assert.equal(store.read('queue_entries/e1')!.status, 'late');
  });
});

describe('grant revocation and verification audit', () => {
  test('completing a visit removes the doctor\'s grant', async () => {
    const { store, deps } = setup(); store.seed('medical_file_access/d1_p1', { doctorId: 'd1', patientId: 'p1' });
    const v = { doctorId: 'd1', patientId: 'p1' };
    assert.equal(await revokeGrantOnVisitCompleted(deps, 'v1', { ...v, status: 'open' }, { ...v, status: 'completed' }), true);
    assert.equal(store.read('medical_file_access/d1_p1'), undefined);
    assert.deepEqual(auditActions(store), ['medical_file_grant_revoked']);
  });
  test('does nothing for other changes, an already completed visit, a missing grant, or another doctor\'s grant', async () => {
    const { store, deps } = setup(); store.seed('medical_file_access/d1_p1', {}); store.seed('medical_file_access/d2_p1', {});
    const v = { doctorId: 'd1', patientId: 'p1' };
    assert.equal(await revokeGrantOnVisitCompleted(deps, 'v1', { ...v, status: 'open' }, { ...v, status: 'open', diagnosis: 'x' }), false);
    assert.equal(await revokeGrantOnVisitCompleted(deps, 'v1', { ...v, status: 'completed' }, { ...v, status: 'completed' }), false);
    assert.equal(await revokeGrantOnVisitCompleted(deps, 'v1', { ...v, status: 'open' }, { patientId: 'p1', status: 'completed' }), false);
    assert.equal(await revokeGrantOnVisitCompleted(deps, 'v1', { ...v, status: 'open' }, { ...v, doctorId: 'd9', status: 'completed' }), false);
    assert.ok(store.read('medical_file_access/d1_p1') && store.read('medical_file_access/d2_p1'));
  });
  test('a doctor verification change is audited, an unchanged one is not', async () => {
    const { store, deps } = setup();
    assert.equal(await auditVerificationChange(deps, 'd1', { verificationStatus: 'pending' }, { verificationStatus: 'approved' }), true);
    assert.equal(await auditVerificationChange(deps, 'd1', { verificationStatus: 'approved', x: 1 }, { verificationStatus: 'approved', x: 2 }), false);
    const entry = [...store.docs.values()].find((d) => d.action === 'doctor_verification_changed')!;
    assert.deepEqual(entry.details, { from: 'pending', to: 'approved' });
  });
});
