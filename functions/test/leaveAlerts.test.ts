import assert from 'node:assert/strict';
import { describe, test } from 'node:test';
import { boost, loadModel, predictWait, sendLeaveAlerts, waitFeatures } from '../src/leaveAlerts.ts';
import { minutes, NOW, setup } from './helpers.ts';

const model = loadModel();

function queue(store: ReturnType<typeof setup>['store'], ahead: number): void {
  // `ahead` waiting patients before p1, plus two finished calls so the doctor's pace is known
  store.seed('queue_entries/old1', { queueId: 'q1', status: 'done', queueType: 'regular', checkedInAt: minutes(-90), calledAt: minutes(-60) });
  store.seed('queue_entries/old2', { queueId: 'q1', status: 'done', queueType: 'regular', checkedInAt: minutes(-80), calledAt: minutes(-40) });
  for (let i = 0; i < ahead; i++) store.seed(`queue_entries/w${i}`, { queueId: 'q1', status: 'waiting', queueType: 'regular', checkedInAt: minutes(-30 + i) });
  store.seed('queue_entries/bk1', { queueId: 'q1', status: 'waiting', queueType: 'regular', checkedInAt: minutes(-10) });
  store.seed('leave_alerts/bk1', { patientId: 'p1', queueId: 'q1', travelMinutes: 20, sent: false, updatedAt: minutes(-5) });
  store.seed('users/p1/fcm_tokens/tokA', { createdAt: NOW });
  store.seed('users/p1/fcm_tokens/tokDead', { createdAt: NOW });
}

describe('wait model in TypeScript', () => {
  test('matches scikit-learn on the golden vectors', () => {
    assert.ok(model.golden.length > 0);
    for (const g of model.golden) {
      for (const q of ['p25', 'p50', 'p75'] as const) {
        assert.ok(Math.abs(boost(model.models[q], g.x as number[]) - (g[q] as number)) < 0.01, q);
      }
    }
  });

  test('features follow the live queue', () => {
    const { store } = setup();
    queue(store, 2);
    const entries = [...store.docs].filter(([p]) => p.startsWith('queue_entries/')).map(([p, data]) => ({ id: p.split('/')[1]!, data }));
    const x = waitFeatures('bk1', entries, NOW)!;
    assert.equal(x[0], 2); // ahead
    assert.equal(x[2], 2); // calls today
    assert.equal(x[3], 20); // 20 minutes between the two calls
    assert.equal(waitFeatures('old1', entries, NOW), undefined); // not waiting
    assert.ok(predictWait(model, x).p25 <= predictWait(model, x).p75);
  });
});

describe('leave alerts job', () => {
  test('sends nothing while there is plenty of time', async () => {
    const { store, deps } = setup();
    queue(store, 12);
    const calls: string[][] = [];
    const n = await sendLeaveAlerts(deps, model, async (t) => { calls.push(t); return []; });
    assert.equal(n, 0);
    assert.equal(calls.length, 0);
    assert.equal(store.read('leave_alerts/bk1')!.sent, false);
  });

  test('sends once when the trip time has caught up with the wait, and drops dead tokens', async () => {
    const { store, deps } = setup();
    queue(store, 0);
    const calls: string[][] = [];
    const push = async (t: string[]): Promise<string[]> => { calls.push(t); return ['tokDead']; };
    assert.equal(await sendLeaveAlerts(deps, model, push), 1);
    assert.deepEqual(calls[0]!.sort(), ['tokA', 'tokDead']);
    assert.equal(store.read('leave_alerts/bk1')!.sent, true);
    assert.equal(store.read('notifications/bk1_leave')!.type, 'leave_now');
    assert.equal(store.read('users/p1/fcm_tokens/tokDead'), undefined);
    assert.notEqual(store.read('users/p1/fcm_tokens/tokA'), undefined);
    assert.equal(await sendLeaveAlerts(deps, model, push), 0); // never twice
    assert.equal(calls.length, 1);
  });

  test('closes the alert once the patient has been called, without a push', async () => {
    const { store, deps } = setup();
    queue(store, 0);
    store.seed('queue_entries/bk1', { queueId: 'q1', status: 'called', queueType: 'regular', checkedInAt: minutes(-10), calledAt: minutes(-1) });
    let pushed = 0;
    await sendLeaveAlerts(deps, model, async () => { pushed++; return []; });
    assert.equal(pushed, 0);
    assert.equal(store.read('leave_alerts/bk1')!.sent, true);
  });

  test('a stale alert is closed', async () => {
    const { store, deps } = setup();
    queue(store, 0);
    store.seed('leave_alerts/bk1', { patientId: 'p1', queueId: 'q1', travelMinutes: 20, sent: false, updatedAt: minutes(-13 * 60) });
    assert.equal(await sendLeaveAlerts(deps, model, async () => []), 0);
    assert.equal(store.read('leave_alerts/bk1')!.reason, 'stale');
  });
});
