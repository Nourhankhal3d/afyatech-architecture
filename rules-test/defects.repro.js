// Defect reproductions found during exploratory testing. NOT part of `npm test`
// (the file name does not match node's test patterns). Run with:
//   firebase emulators:exec --config ../firebase.json --only firestore --project demo-afyatech "node --test defects.repro.js"
// Each test states the CORRECT behaviour. A failing test = a confirmed defect.
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { Timestamp, collection, doc, getDocs, query, serverTimestamp, setDoc, updateDoc, where, writeBatch } from 'firebase/firestore';

let env;
const now = () => Timestamp.now();
const later = (ms) => Timestamp.fromMillis(Date.now() + ms);
const DAY = 86_400_000;
const START = later(DAY);

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-afyatech',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});
after(async () => env.cleanup());
const as = (uid) => env.authenticatedContext(uid).firestore();

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    const put = (path, data) => setDoc(doc(db, path), data);
    for (const [id, role] of [['p1', 'patient'], ['p2', 'patient'], ['d1', 'doctor'], ['a1', 'administrator']]) await put(`users/${id}`, { role });
    await put('doctors/d1', { verificationStatus: 'approved' });
    const s = (o) => ({ doctorId: 'd1', branchId: 'b1', start: START, end: later(DAY + 900_000), status: 'free', ...o });
    await put('slots/slotFree1', s());
    await put('slots/slotFree2', s());
    await put('slots/slotBooked', s({ status: 'booked', bookingId: 'bk-conf' }));
    const b = (o) => ({ patientId: 'p1', doctorId: 'd1', branchId: 'b1', slotId: 'x', slotStart: START, status: 'confirmed', source: 'app', heldAt: now(), intake: {}, ...o });
    await put('bookings/bk-conf', b({ slotId: 'slotBooked' }));
    await put('bookings/bk-called', b());
    await put('bookings/bk-wait', b());
    await put('bookings/bk-done', b());
    await put('payments/bk-called', { doctorId: 'd1', branchId: 'b1', amountPiasters: 50000, status: 'paid', paidAt: now() });
    const q = (o) => ({ queueId: 'd1_b1', branchId: 'b1', patientId: 'p1', queueType: 'regular', status: 'waiting', checkedInAt: now(), calledAt: null, ...o });
    await put('queue_entries/bk-called', q({ status: 'called', calledAt: now() }));
    await put('queue_entries/bk-done', q({ status: 'done' }));
    await put('queue_entries/bk-wait', q());
  });
});

const hold = (db, id, slotId) => {
  const batch = writeBatch(db);
  batch.set(doc(db, 'bookings', id), {
    patientId: 'p1', doctorId: 'd1', branchId: 'b1', slotId, slotStart: START,
    status: 'paymentPending', source: 'app', heldAt: serverTimestamp(), intake: {},
  });
  batch.update(doc(db, 'slots', slotId), { status: 'held', bookingId: id });
  return batch.commit();
};

describe('RL-01 doctor can rewrite the state of a queue entry', () => {
  test('a finished (done) entry cannot be called again', async () => {
    await assertFails(updateDoc(doc(as('d1'), 'queue_entries/bk-done'), { status: 'called' }));
  });
  test('a waiting patient cannot be marked done without being called', async () => {
    await assertFails(updateDoc(doc(as('d1'), 'queue_entries/bk-wait'), { status: 'done' }));
  });
});

describe('RL-01c exploit chain: revive a finished entry, then regain the medical file', () => {
  test('after the visit is over the doctor cannot get access to the patient file again', async () => {
    const d1 = as('d1');
    await updateDoc(doc(d1, 'queue_entries/bk-done'), { status: 'called' }); // step 1 (allowed today)
    await assertFails(setDoc(doc(d1, 'medical_file_access/d1_p1'), {
      doctorId: 'd1', patientId: 'p1', bookingId: 'bk-done', grantedAt: serverTimestamp(),
    })); // step 2: must be refused
  });
});

describe('RL-02 queue privacy', () => {
  test('an unrelated patient cannot read the entries of someone else\'s queue', async () => {
    await assertFails(getDocs(query(collection(as('p2'), 'queue_entries'), where('queueId', '==', 'd1_b1'))));
  });
});

describe('RL-03 slot hoarding', () => {
  test('one patient cannot hold a second slot of the same doctor at the same time', async () => {
    await assertSucceeds(hold(as('p1'), 'n1', 'slotFree1'));
    await assertFails(hold(as('p1'), 'n2', 'slotFree2'));
  });
});

describe('RL-04 audit log', () => {
  test('a patient cannot write audit entries about a patient id that does not exist', async () => {
    await assertFails(setDoc(doc(as('p1'), 'audit_logs/spam1'), {
      actorId: 'p1', actorRole: 'patient', patientId: 'does-not-exist', action: 'open_medical_file', allowed: false, at: serverTimestamp(),
    }));
  });
});

describe('RL-05 doctors registry', () => {
  test('a patient account cannot create a doctor profile', async () => {
    await assertFails(setDoc(doc(as('p1'), 'doctors/p1'), { verificationStatus: 'pending' }));
  });
});

describe('RL-06 cancelling during the consultation', () => {
  test('a patient cannot cancel a booking whose queue entry is already called', async () => {
    await assertFails(updateDoc(doc(as('p1'), 'bookings/bk-called'), { status: 'cancelled' }));
  });
});
