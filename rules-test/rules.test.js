import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { Timestamp, collection, deleteDoc, deleteField, doc, getCountFromServer, getDoc, getDocs, query, runTransaction, serverTimestamp, setDoc, updateDoc, where, writeBatch } from 'firebase/firestore';

let env;
const now = () => Timestamp.now();
const later = (ms) => Timestamp.fromMillis(Date.now() + ms);
const DAY = 86_400_000;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-afyatech',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});
after(async () => env.cleanup());

const as = (uid) => env.authenticatedContext(uid).firestore();
const anon = () => env.unauthenticatedContext().firestore();

const booking = (o = {}) => ({
  patientId: 'p1', doctorId: 'd1', branchId: 'b1', slotId: 'slotFree1', slotStart: later(DAY),
  status: 'paymentPending', source: 'app', heldAt: serverTimestamp(), intake: {}, ...o,
});
const slot = (o = {}) => ({ doctorId: 'd1', branchId: 'b1', start: later(DAY), end: later(DAY + 900_000), status: 'free', ...o });

// slots get a fixed start so a booking can match it
const START = later(DAY);

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    const put = (path, data) => setDoc(doc(db, path), data);
    for (const [id, role] of [['p1', 'patient'], ['pL', 'Patient'], ['p2', 'patient'], ['d1', 'doctor'], ['d2', 'doctor'],
      ['dp', 'doctor'], ['r0', 'receptionist'], ['a1', 'administrator']]) await put(`users/${id}`, { role });
    // receptionists work at the branches in branchIds; r0 has none
    await put('users/r1', { role: 'receptionist', branchIds: ['b1'] });
    await put('users/r2', { role: 'receptionist', branchIds: ['b2'] });
    await put('doctors/d1', { verificationStatus: 'approved' });
    await put('doctors/d2', { verificationStatus: 'approved' });
    await put('doctors/dp', { verificationStatus: 'pending' });

    const s = (o) => ({ doctorId: 'd1', branchId: 'b1', start: START, end: later(DAY + 900_000), status: 'free', ...o });
    await put('slots/slotFree1', s());
    await put('slots/slotFree2', s());
    await put('slots/slotFreeRec', s());
    await put('slots/slotHeldP1', s({ status: 'held', bookingId: 'bk-pending' }));
    await put('slots/slotBookedP1', s({ status: 'booked', bookingId: 'bk-conf' }));
    await put('slots/slotHeldRec', s({ status: 'held', bookingId: 'bk-clinic' }));

    const b = (o) => booking({ slotStart: START, ...o });
    await put('bookings/bk-pending', b({ slotId: 'slotHeldP1' }));
    await put('bookings/bk-conf', b({ slotId: 'slotBookedP1', status: 'confirmed' }));
    await put('bookings/bk-clinic', b({ patientId: 'p2', slotId: 'slotHeldRec', source: 'reception' }));
    await put('bookings/bk-unpaid', b({ slotId: 'x1', status: 'confirmed' }));
    await put('bookings/bk-called', b({ slotId: 'x2', status: 'confirmed' }));
    await put('bookings/bk-wait', b({ slotId: 'x3', status: 'confirmed' }));
    await put('bookings/bk-legacy', b({ patientId: 'pL', slotId: 'x4', status: 'confirmed' }));
    const pay = (o) => ({ doctorId: 'd1', branchId: 'b1', amountPiasters: 50000, paidAt: now(), ...o });
    await put('payments/bk-conf', pay({ status: 'paid' }));
    await put('payments/bk-called', pay({ status: 'paid' }));
    await put('payments/bk-unpaid', pay({ status: 'pending' }));

    const q = (o) => ({ queueId: 'd1_b1', branchId: 'b1', patientId: 'p1', queueType: 'regular', status: 'waiting', checkedInAt: now(), calledAt: null, ...o });
    await put('queue_entries/bk-called', q({ status: 'called', calledAt: now() }));
    await put('queue_entries/bk-wait', q());
    await put('queue_entries/bk-late', q({ status: 'late' }));

    await put('medical_file_access/d1_p1', { doctorId: 'd1', patientId: 'p1', bookingId: 'bk-called' });
    await put('medical_files/p1', { notes: 'p1 file' });
    await put('medical_files/p2', { notes: 'p2 file' });
    await put('visits/v1', { bookingId: 'bk-called', patientId: 'p1', doctorId: 'd1', status: 'open' });
    await put('visits/v2', { bookingId: 'bk-unpaid', patientId: 'p1', doctorId: 'd1', status: 'open' });
  });
});

const hold = (db, id, data, slotId) => {
  const batch = writeBatch(db);
  batch.set(doc(db, 'bookings', id), data);
  batch.update(doc(db, 'slots', slotId), { status: 'held', bookingId: id });
  return batch.commit();
};
const newBooking = (o = {}) => booking({ slotStart: START, ...o });

describe('role compatibility', () => {
  test('a legacy "Patient" user can hold a slot like a "patient"', async () => {
    await assertSucceeds(hold(as('pL'), 'n1', newBooking({ patientId: 'pL' }), 'slotFree1'));
  });
  test('a new user can register as patient or doctor, not as administrator', async () => {
    await assertSucceeds(setDoc(doc(as('new1'), 'users/new1'), { role: 'patient' }));
    await assertSucceeds(setDoc(doc(as('new2'), 'users/new2'), { role: 'Patient' }));
    await assertFails(setDoc(doc(as('new3'), 'users/new3'), { role: 'administrator' }));
    await assertFails(setDoc(doc(as('new4'), 'users/new4'), { role: 'receptionist' }));
  });
  test('a user cannot change his or her own role', async () => {
    await assertFails(updateDoc(doc(as('p1'), 'users/p1'), { role: 'administrator' }));
  });
  test('a user cannot change his or her own branches, and cannot self-register with them', async () => {
    await assertFails(updateDoc(doc(as('r1'), 'users/r1'), { branchIds: ['b1', 'b2'] }));
    await assertFails(updateDoc(doc(as('p1'), 'users/p1'), { branchIds: ['b1'] }));
    await assertFails(setDoc(doc(as('new5'), 'users/new5'), { role: 'patient', branchIds: ['b1'] }));
    await assertSucceeds(updateDoc(doc(as('p1'), 'users/p1'), { displayName: 'Nour' }));
    await assertSucceeds(updateDoc(doc(as('pL'), 'users/pL'), { displayName: 'Legacy' }));
  });
  test('an unauthenticated client can do nothing', async () => {
    await assertFails(getDoc(doc(anon(), 'slots/slotFree1')));
  });
});

describe('bookings', () => {
  test('a patient reads his or her own booking, not another patient\'s', async () => {
    await assertSucceeds(getDoc(doc(as('p1'), 'bookings/bk-conf')));
    await assertFails(getDoc(doc(as('p2'), 'bookings/bk-conf')));
  });
  test('only the booking\'s own doctor reads it', async () => {
    await assertSucceeds(getDoc(doc(as('d1'), 'bookings/bk-conf')));
    await assertFails(getDoc(doc(as('d2'), 'bookings/bk-conf')));
  });
  test('a patient holds a free slot with a valid paymentPending booking', async () => {
    await assertSucceeds(hold(as('p1'), 'n1', newBooking(), 'slotFree1'));
  });
  test('a patient cannot create a booking for another patient', async () => {
    await assertFails(hold(as('p1'), 'n1', newBooking({ patientId: 'p2' }), 'slotFree1'));
  });
  test('a patient cannot create a booking that is already confirmed', async () => {
    await assertFails(hold(as('p1'), 'n1', newBooking({ status: 'confirmed' }), 'slotFree1'));
  });
  test('a patient cannot add server-controlled fields to a booking', async () => {
    await assertFails(hold(as('p1'), 'n1', newBooking({ paymentStatus: 'paid' }), 'slotFree1'));
  });
  test('a patient cannot book as the reception source', async () => {
    await assertFails(hold(as('p1'), 'n1', newBooking({ source: 'reception' }), 'slotFree1'));
  });
  test('a patient cannot hold a slot that is not free', async () => {
    await assertFails(hold(as('p1'), 'n1', newBooking({ slotId: 'slotHeldP1' }), 'slotHeldP1'));
  });
  test('a booking must match the doctor of its slot', async () => {
    await assertFails(hold(as('p1'), 'n1', newBooking({ doctorId: 'd2' }), 'slotFree1'));
  });
  test('a client cannot choose its own hold expiry time', async () => {
    await assertFails(hold(as('p1'), 'n1', newBooking({ holdExpiresAt: later(DAY) }), 'slotFree1'));
  });
  test('the hold start must be the server timestamp, not a client clock value', async () => {
    await assertFails(hold(as('p1'), 'n1', newBooking({ heldAt: later(DAY) }), 'slotFree1'));
    await assertFails(hold(as('p1'), 'n1', newBooking({ heldAt: now() }), 'slotFree1'));
  });
  test('a hold without a heldAt is rejected', async () => {
    const data = newBooking();
    delete data.heldAt;
    await assertFails(hold(as('p1'), 'n1', data, 'slotFree1'));
  });
  test('a receptionist cannot create an online (app) booking', async () => {
    await assertFails(hold(as('r1'), 'n1', newBooking({ patientId: 'p2', source: 'app' }), 'slotFree1'));
  });
  test('a patient cannot hold and book a slot in the same write', async () => {
    const db = as('p1');
    const b = writeBatch(db);
    b.set(doc(db, 'bookings/n1'), newBooking({ status: 'confirmed' }));
    b.update(doc(db, 'slots/slotFree1'), { status: 'booked', bookingId: 'n1' });
    await assertFails(b.commit());
  });
  test('a legacy "Patient" cancels his or her own booking', async () => {
    await assertSucceeds(updateDoc(doc(as('pL'), 'bookings/bk-legacy'), { status: 'cancelled' }));
    await assertFails(updateDoc(doc(as('p1'), 'bookings/bk-legacy'), { status: 'cancelled' }));
  });
  test('a booking that does not exist reads as not found, without permission-denied', async () => {
    const snap = await assertSucceeds(getDoc(doc(as('p1'), 'bookings/does-not-exist')));
    assert.equal(snap.exists(), false);
  });
  test('an existing booking stays hidden from other patients and doctors', async () => {
    await assertFails(getDoc(doc(as('p2'), 'bookings/bk-conf')));
    await assertFails(getDoc(doc(as('d2'), 'bookings/bk-conf')));
  });
  test('list queries must be limited to the caller\'s own bookings', async () => {
    const bookings = (uid) => collection(as(uid), 'bookings');
    await assertSucceeds(getDocs(query(bookings('p1'), where('patientId', '==', 'p1'))));
    await assertFails(getDocs(query(bookings('p1'), where('patientId', '==', 'p2'))));
    await assertFails(getDocs(bookings('p1')));
    await assertSucceeds(getDocs(query(bookings('d1'), where('doctorId', '==', 'd1'))));
    await assertFails(getDocs(query(bookings('d1'), where('doctorId', '==', 'd2'))));
    await assertFails(getDocs(bookings('d1')));
    await assertSucceeds(getDocs(query(bookings('r1'), where('branchId', '==', 'b1'))));
  });
  test('a patient cannot confirm his or her own unpaid booking', async () => {
    await assertFails(updateDoc(doc(as('p1'), 'bookings/bk-pending'), { status: 'confirmed' }));
  });
  test('a patient cannot change patientId, doctorId or slotId', async () => {
    for (const f of [{ patientId: 'p2' }, { doctorId: 'd2' }, { slotId: 'slotFree2' }, { paymentStatus: 'paid' }]) {
      await assertFails(updateDoc(doc(as('p1'), 'bookings/bk-pending'), f));
    }
  });
  test('a patient cannot mark a booking as expired', async () => {
    await assertFails(updateDoc(doc(as('p1'), 'bookings/bk-pending'), { status: 'expired' }));
  });
  test('a patient cancels his or her own booking, not another\'s', async () => {
    await assertSucceeds(updateDoc(doc(as('p1'), 'bookings/bk-conf'), { status: 'cancelled' }));
    await assertFails(updateDoc(doc(as('p2'), 'bookings/bk-pending'), { status: 'cancelled' }));
  });
  test('a receptionist confirms a reception booking but not an online one', async () => {
    await assertSucceeds(updateDoc(doc(as('r1'), 'bookings/bk-clinic'), { status: 'confirmed' }));
    await assertFails(updateDoc(doc(as('r1'), 'bookings/bk-pending'), { status: 'confirmed' }));
  });
  test('a receptionist cannot change protected fields', async () => {
    await assertFails(updateDoc(doc(as('r1'), 'bookings/bk-clinic'), { patientId: 'p1' }));
  });
  test('a receptionist creates a reception booking for a patient', async () => {
    await assertSucceeds(hold(as('r1'), 'n1', newBooking({ patientId: 'p2', source: 'reception', slotId: 'slotFreeRec' }), 'slotFreeRec'));
  });
  test('nobody can delete a booking', async () => {
    for (const u of ['p1', 'r1', 'a1']) await assertFails(deleteDoc(doc(as(u), 'bookings/bk-conf')));
  });
});

describe('slots', () => {
  test('a patient cannot create a slot', async () => {
    await assertFails(setDoc(doc(as('p1'), 'slots/new'), slot()));
  });
  test('a patient cannot book or free a slot directly, or change its protected fields', async () => {
    for (const f of [{ status: 'booked' }, { status: 'held', bookingId: 'ghost' }, { doctorId: 'd2' }, { start: later(2 * DAY) }]) {
      await assertFails(updateDoc(doc(as('p1'), 'slots/slotFree1'), f));
    }
    await assertFails(updateDoc(doc(as('p1'), 'slots/slotBookedP1'), { status: 'free', bookingId: deleteField() }));
  });
  test('a patient cannot hold a slot for another patient\'s booking', async () => {
    await assertFails(hold(as('p2'), 'n1', newBooking({ patientId: 'p1' }), 'slotFree1'));
  });
  test('an approved doctor creates free slots for himself or herself only', async () => {
    await assertSucceeds(setDoc(doc(as('d1'), 'slots/new'), slot()));
    await assertFails(setDoc(doc(as('d1'), 'slots/new2'), slot({ doctorId: 'd2' })));
    await assertFails(setDoc(doc(as('d1'), 'slots/new3'), slot({ status: 'booked' })));
    await assertFails(setDoc(doc(as('d1'), 'slots/new4'), slot({ bookingId: 'x' })));
  });
  test('a doctor whose verification is pending cannot create slots', async () => {
    await assertFails(setDoc(doc(as('dp'), 'slots/new'), slot({ doctorId: 'dp' })));
  });
  test('a doctor cannot change slot status, and deletes only his or her own free slots', async () => {
    await assertFails(updateDoc(doc(as('d1'), 'slots/slotFree1'), { status: 'booked' }));
    await assertSucceeds(deleteDoc(doc(as('d1'), 'slots/slotFree1')));
    await assertFails(deleteDoc(doc(as('d1'), 'slots/slotBookedP1')));
    await assertFails(deleteDoc(doc(as('d2'), 'slots/slotFree2')));
  });
  test('a patient frees the slot only together with cancelling his or her own booking', async () => {
    const cancel = (uid) => {
      const db = as(uid);
      const b = writeBatch(db);
      b.update(doc(db, 'bookings/bk-conf'), { status: 'cancelled' });
      b.update(doc(db, 'slots/slotBookedP1'), { status: 'free', bookingId: deleteField() });
      return b.commit();
    };
    await assertFails(cancel('p2'));
    await assertSucceeds(cancel('p1'));
  });
  test('a receptionist confirms a reception booking and books the slot in one step', async () => {
    const db = as('r1');
    const b = writeBatch(db);
    b.update(doc(db, 'bookings/bk-clinic'), { status: 'confirmed' });
    b.update(doc(db, 'slots/slotHeldRec'), { status: 'booked' });
    await assertSucceeds(b.commit());
  });
  test('a slot cannot become booked without a confirmed booking', async () => {
    await assertFails(updateDoc(doc(as('r1'), 'slots/slotHeldP1'), { status: 'booked' }));
  });
});

describe('queue', () => {
  const entry = (o = {}) => ({ queueId: 'd1_b1', branchId: 'b1', patientId: 'p1', queueType: 'regular', status: 'waiting', checkedInAt: serverTimestamp(), calledAt: null, ...o });
  test('a patient checks in to a confirmed, paid booking of his or her own', async () => {
    await assertSucceeds(setDoc(doc(as('p1'), 'queue_entries/bk-conf'), entry()));
  });
  test('a patient cannot check in with another patient\'s booking', async () => {
    await assertFails(setDoc(doc(as('p2'), 'queue_entries/bk-conf'), entry({ patientId: 'p2' })));
    await assertFails(setDoc(doc(as('p2'), 'queue_entries/bk-conf'), entry()));
  });
  test('check-in is refused when the fee is not recorded or the booking is not confirmed', async () => {
    await assertFails(setDoc(doc(as('p1'), 'queue_entries/bk-unpaid'), entry()));
    await assertFails(setDoc(doc(as('p1'), 'queue_entries/bk-pending'), entry()));
  });
  test('a patient cannot check in as priority, as called, or into another queue', async () => {
    await assertFails(setDoc(doc(as('p1'), 'queue_entries/bk-conf'), entry({ queueType: 'priority' })));
    await assertFails(setDoc(doc(as('p1'), 'queue_entries/bk-conf'), entry({ status: 'called' })));
    await assertFails(setDoc(doc(as('p1'), 'queue_entries/bk-conf'), entry({ queueId: 'd2_b1' })));
  });
  test('a patient cannot check in twice (reset an existing entry)', async () => {
    await assertFails(setDoc(doc(as('p1'), 'queue_entries/bk-called'), entry()));
  });
  test('a patient cannot change his or her own queue entry, except to decline when late', async () => {
    await assertFails(updateDoc(doc(as('p1'), 'queue_entries/bk-wait'), { queueType: 'priority' }));
    await assertFails(updateDoc(doc(as('p1'), 'queue_entries/bk-called'), { status: 'done' }));
    await assertFails(updateDoc(doc(as('p1'), 'queue_entries/bk-wait'), { status: 'removed' }));
    await assertFails(updateDoc(doc(as('p1'), 'queue_entries/bk-late'), { status: 'waiting', checkedInAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(doc(as('p1'), 'queue_entries/bk-late'), { status: 'removed' }));
  });
  test('a receptionist moves to priority and lets a late patient rejoin', async () => {
    await assertSucceeds(updateDoc(doc(as('r1'), 'queue_entries/bk-wait'), { queueType: 'priority' }));
    await assertSucceeds(updateDoc(doc(as('r1'), 'queue_entries/bk-late'), { status: 'waiting', queueType: 'regular', checkedInAt: serverTimestamp() }));
  });
  test('a receptionist cannot change the patient of an entry', async () => {
    await assertFails(updateDoc(doc(as('r1'), 'queue_entries/bk-wait'), { patientId: 'p2' }));
  });
  test('the queue\'s own doctor calls and completes, another doctor cannot', async () => {
    await assertSucceeds(updateDoc(doc(as('d1'), 'queue_entries/bk-wait'), { status: 'called', calledAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(doc(as('d1'), 'queue_entries/bk-called'), { status: 'done' }));
    await assertFails(updateDoc(doc(as('d2'), 'queue_entries/bk-wait'), { status: 'called', calledAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(as('d1'), 'queue_entries/bk-wait'), { patientId: 'p2' }));
  });
  test('check-in time must be the server timestamp, not a client clock value', async () => {
    await assertFails(setDoc(doc(as('p1'), 'queue_entries/bk-conf'), entry({ checkedInAt: now() })));
    await assertFails(setDoc(doc(as('p1'), 'queue_entries/bk-conf'), entry({ checkedInAt: later(DAY) })));
  });
  test('calledAt must be the server timestamp, not a client clock value', async () => {
    await assertFails(updateDoc(doc(as('d1'), 'queue_entries/bk-wait'), { status: 'called', calledAt: now() }));
    await assertFails(updateDoc(doc(as('r1'), 'queue_entries/bk-wait'), { status: 'called', calledAt: now() }));
  });
  test('a rejoin must write a server check-in time', async () => {
    await assertFails(updateDoc(doc(as('r1'), 'queue_entries/bk-late'), { status: 'waiting', queueType: 'regular', checkedInAt: now() }));
  });
  // The Dart repository (QueueRepository.checkIn) reads the entry first in a transaction and
  // writes only when it does not exist. These tests run that same sequence.
  const checkInTx = (db, id) => runTransaction(db, async (tx) => {
    const ref = doc(db, 'queue_entries', id);
    if ((await tx.get(ref)).exists()) return 'existing';
    tx.set(ref, entry());
    return 'created';
  });
  test('check-in is idempotent: a repeat finds the entry and creates no duplicate', async () => {
    const db = as('p1');
    assert.equal(await assertSucceeds(checkInTx(db, 'bk-conf')), 'created');
    const first = (await getDoc(doc(db, 'queue_entries/bk-conf'))).data();
    assert.equal(await assertSucceeds(checkInTx(db, 'bk-conf')), 'existing');
    const second = (await getDoc(doc(db, 'queue_entries/bk-conf'))).data();
    assert.deepEqual(second.checkedInAt, first.checkedInAt);
  });
  test('a repeat check-in cannot reset an entry that is already being served', async () => {
    assert.equal(await assertSucceeds(checkInTx(as('p1'), 'bk-called')), 'existing');
    const data = (await getDoc(doc(as('p1'), 'queue_entries/bk-called'))).data();
    assert.equal(data.status, 'called');
  });
  test('nobody can delete a queue entry', async () => {
    for (const u of ['p1', 'r1', 'd1', 'a1']) await assertFails(deleteDoc(doc(as(u), 'queue_entries/bk-wait')));
  });
});

describe('medical files and access grants', () => {
  const grant = (o = {}) => ({ doctorId: 'd1', patientId: 'p1', bookingId: 'bk-called', grantedAt: serverTimestamp(), ...o });
  test('an approved doctor is granted access when the patient has been called', async () => {
    await env.withSecurityRulesDisabled((c) => deleteDoc(doc(c.firestore(), 'medical_file_access/d1_p1')));
    await assertSucceeds(setDoc(doc(as('d1'), 'medical_file_access/d1_p1'), grant()));
  });
  test('a doctor cannot grant himself or herself access to an arbitrary patient', async () => {
    await assertFails(setDoc(doc(as('d1'), 'medical_file_access/d1_p2'), grant({ patientId: 'p2' })));
    await assertFails(setDoc(doc(as('d1'), 'medical_file_access/d1_p2'), grant({ patientId: 'p2', bookingId: 'bk-clinic' })));
  });
  test('a grant needs the queue entry to be called', async () => {
    await assertFails(setDoc(doc(as('d1'), 'medical_file_access/d1_p1'), grant({ bookingId: 'bk-wait' })));
  });
  test('a doctor cannot create a grant in another doctor\'s name or for another doctor\'s booking', async () => {
    await assertFails(setDoc(doc(as('d2'), 'medical_file_access/d1_p1'), grant({ doctorId: 'd1' })));
    await assertFails(setDoc(doc(as('d2'), 'medical_file_access/d2_p1'), grant({ doctorId: 'd2' })));
  });
  test('patients, receptionists, administrators and unapproved doctors cannot create grants', async () => {
    for (const u of ['p1', 'r1', 'a1']) await assertFails(setDoc(doc(as(u), 'medical_file_access/d1_p1'), grant()));
    await assertFails(setDoc(doc(as('dp'), 'medical_file_access/dp_p1'), grant({ doctorId: 'dp' })));
  });
  test('a grant record cannot be forged with extra fields or a client timestamp', async () => {
    await assertFails(setDoc(doc(as('d1'), 'medical_file_access/d1_p1'), grant({ extra: 1 })));
    await assertFails(setDoc(doc(as('d1'), 'medical_file_access/d1_p1'), grant({ grantedAt: now() })));
  });
  test('only the doctor or the patient reads a grant', async () => {
    await assertSucceeds(getDoc(doc(as('d1'), 'medical_file_access/d1_p1')));
    await assertSucceeds(getDoc(doc(as('p1'), 'medical_file_access/d1_p1')));
    await assertFails(getDoc(doc(as('d2'), 'medical_file_access/d1_p1')));
    await assertFails(getDoc(doc(as('p2'), 'medical_file_access/d1_p1')));
  });
  test('a doctor with a grant reads and writes the file; without a grant, neither', async () => {
    await assertSucceeds(getDoc(doc(as('d1'), 'medical_files/p1')));
    await assertSucceeds(updateDoc(doc(as('d1'), 'medical_files/p1'), { notes: 'seen' }));
    await assertFails(getDoc(doc(as('d1'), 'medical_files/p2')));
    await assertFails(setDoc(doc(as('d1'), 'medical_files/p2'), { notes: 'x' }));
    await assertFails(getDoc(doc(as('d2'), 'medical_files/p1')));
  });
  test('a patient reads only his or her own file and cannot write or delete it', async () => {
    await assertSucceeds(getDoc(doc(as('p1'), 'medical_files/p1')));
    await assertFails(getDoc(doc(as('p1'), 'medical_files/p2')));
    await assertFails(updateDoc(doc(as('p1'), 'medical_files/p1'), { notes: 'edit' }));
    await assertFails(deleteDoc(doc(as('d1'), 'medical_files/p1')));
  });
  test('a receptionist or administrator never reads clinical content', async () => {
    for (const u of ['r1', 'a1']) await assertFails(getDoc(doc(as(u), 'medical_files/p1')));
  });
  test('a visit is readable by its doctor and patient only', async () => {
    await assertSucceeds(getDoc(doc(as('d1'), 'visits/v1')));
    await assertSucceeds(getDoc(doc(as('p1'), 'visits/v1')));
    await assertFails(getDoc(doc(as('d2'), 'visits/v1')));
    await assertFails(getDoc(doc(as('p2'), 'visits/v1')));
  });
  test('a visit cannot be completed before payment is recorded', async () => {
    await assertFails(updateDoc(doc(as('d1'), 'visits/v2'), { status: 'completed', completedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(doc(as('d1'), 'visits/v1'), { status: 'completed', completedAt: serverTimestamp() }));
  });
  test('a doctor cannot change the patient or doctor of a visit, nor open a visit without a grant', async () => {
    await assertFails(updateDoc(doc(as('d1'), 'visits/v1'), { patientId: 'p2' }));
    await assertFails(setDoc(doc(as('d1'), 'visits/new'), { bookingId: 'bk-clinic', patientId: 'p2', doctorId: 'd1', status: 'open' }));
    await assertSucceeds(setDoc(doc(as('d1'), 'visits/new'), { bookingId: 'bk-called', patientId: 'p1', doctorId: 'd1', status: 'open' }));
  });
});

describe('logs', () => {
  const audit = (o = {}) => ({ actorId: 'p1', actorRole: 'patient', patientId: 'p1', action: 'open_medical_file', allowed: true, at: serverTimestamp(), ...o });
  test('a patient logs a real access to his or her own file', async () => {
    await assertSucceeds(setDoc(doc(as('p1'), 'audit_logs/a1'), audit()));
  });
  test('a user cannot write an audit entry in someone else\'s name', async () => {
    await assertFails(setDoc(doc(as('p2'), 'audit_logs/a1'), audit()));
    await assertFails(setDoc(doc(as('p1'), 'audit_logs/a1'), audit({ actorRole: 'administrator' })));
  });
  test('an audit entry cannot lie about whether access was allowed', async () => {
    await assertFails(setDoc(doc(as('p1'), 'audit_logs/a1'), audit({ patientId: 'p2', allowed: true })));
    await assertSucceeds(setDoc(doc(as('p1'), 'audit_logs/a2'), audit({ patientId: 'p2', allowed: false })));
    await assertFails(setDoc(doc(as('p1'), 'audit_logs/a3'), audit({ allowed: false })));
  });
  test('a doctor\'s audit entry matches the grant', async () => {
    const d = (uid, o) => audit({ actorId: uid, actorRole: 'doctor', ...o });
    await assertSucceeds(setDoc(doc(as('d1'), 'audit_logs/a1'), d('d1', { allowed: true })));
    await assertFails(setDoc(doc(as('d2'), 'audit_logs/a2'), d('d2', { allowed: true })));
    await assertSucceeds(setDoc(doc(as('d2'), 'audit_logs/a3'), d('d2', { allowed: false })));
  });
  test('an audit entry needs a server timestamp and a fixed set of fields', async () => {
    await assertFails(setDoc(doc(as('p1'), 'audit_logs/a1'), audit({ at: now() })));
    await assertFails(setDoc(doc(as('p1'), 'audit_logs/a2'), audit({ note: 'x' })));
    await assertFails(setDoc(doc(as('p1'), 'audit_logs/a3'), audit({ action: 'delete_everything' })));
  });
  test('audit entries are append-only and readable by an administrator only', async () => {
    await assertSucceeds(setDoc(doc(as('p1'), 'audit_logs/a1'), audit()));
    await assertFails(updateDoc(doc(as('p1'), 'audit_logs/a1'), { allowed: false }));
    await assertFails(deleteDoc(doc(as('a1'), 'audit_logs/a1')));
    await assertSucceeds(getDoc(doc(as('a1'), 'audit_logs/a1')));
    await assertFails(getDoc(doc(as('p1'), 'audit_logs/a1')));
  });

  const note = (o = {}) => ({ userId: 'p1', channel: 'sms', delivered: false, attempt: 1, at: serverTimestamp(), ...o });
  test('a patient cannot write a notification log; staff can write a valid one', async () => {
    await assertFails(setDoc(doc(as('p1'), 'notification_logs/n1'), note()));
    await assertSucceeds(setDoc(doc(as('d1'), 'notification_logs/n1'), note()));
    await assertSucceeds(setDoc(doc(as('r1'), 'notification_logs/n2'), note({ channel: 'push', delivered: true })));
  });
  test('a notification log must be well formed, and cannot be changed or deleted', async () => {
    await assertFails(setDoc(doc(as('d1'), 'notification_logs/n1'), note({ channel: 'pigeon' })));
    await assertFails(setDoc(doc(as('d1'), 'notification_logs/n2'), note({ attempt: 99 })));
    await assertFails(setDoc(doc(as('d1'), 'notification_logs/n3'), note({ at: now() })));
    await assertSucceeds(setDoc(doc(as('d1'), 'notification_logs/n4'), note()));
    await assertFails(updateDoc(doc(as('d1'), 'notification_logs/n4'), { delivered: true }));
    await assertFails(deleteDoc(doc(as('a1'), 'notification_logs/n4')));
    await assertFails(getDoc(doc(as('p1'), 'notification_logs/n4')));
  });
});

describe('branches', () => {
  test('anyone signed in reads, only an administrator writes', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => setDoc(doc(ctx.firestore(), 'branches/b1'), { name: 'Main' }));
    await assertSucceeds(getDoc(doc(as('p1'), 'branches/b1')));
    await assertSucceeds(getDoc(doc(as('d1'), 'branches/b1')));
    await assertFails(getDoc(doc(anon(), 'branches/b1')));
    await assertSucceeds(setDoc(doc(as('a1'), 'branches/b2'), { name: 'North' }));
    for (const u of ['p1', 'd1', 'r1']) {
      await assertFails(setDoc(doc(as(u), 'branches/b3'), { name: 'X' }));
      await assertFails(updateDoc(doc(as(u), 'branches/b1'), { name: 'Y' }));
    }
  });
});

describe('subscriptions and invoices are read-only for their owner (FR-122, FR-123)', () => {
  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, 'subscriptions/d1'), { doctorId: 'd1', startDate: now(), paidUntil: null });
      await setDoc(doc(db, 'invoices/inv1'), { doctorId: 'd1', amountPiasters: 50000 });
    });
  });
  test('a doctor reads only his or her own subscription and invoices', async () => {
    await assertSucceeds(getDoc(doc(as('d1'), 'subscriptions/d1')));
    await assertSucceeds(getDoc(doc(as('d1'), 'invoices/inv1')));
    await assertSucceeds(getDocs(query(collection(as('d1'), 'invoices'), where('doctorId', '==', 'd1'))));
    await assertFails(getDoc(doc(as('d2'), 'subscriptions/d1')));
    await assertFails(getDoc(doc(as('d2'), 'invoices/inv1')));
    await assertFails(getDoc(doc(as('p1'), 'invoices/inv1')));
    await assertFails(getDoc(doc(as('r1'), 'subscriptions/d1')));
  });
  test('a doctor cannot create, extend or delete a subscription or an invoice', async () => {
    await assertFails(setDoc(doc(as('d1'), 'subscriptions/d1'), { doctorId: 'd1', startDate: now(), paidUntil: later(DAY * 365) }));
    await assertFails(updateDoc(doc(as('d1'), 'subscriptions/d1'), { paidUntil: later(DAY * 365) }));
    await assertFails(setDoc(doc(as('d1'), 'invoices/inv2'), { doctorId: 'd1', amountPiasters: 1 }));
    await assertFails(deleteDoc(doc(as('d1'), 'invoices/inv1')));
  });
});

describe('money and refunds stay server-side', () => {
  test('no client writes payments, balances or invoices', async () => {
    for (const u of ['p1', 'r1', 'd1', 'a1']) {
      await assertFails(setDoc(doc(as(u), 'payments/bk-conf'), { status: 'paid' }));
      await assertFails(updateDoc(doc(as(u), 'payments/bk-unpaid'), { status: 'paid' }));
      await assertFails(setDoc(doc(as(u), 'account_balances/p1'), { balance: 999999 }));
      await assertFails(setDoc(doc(as(u), 'account_balances/p1'), { amountPiasters: 999999 }));
      await assertFails(updateDoc(doc(as(u), 'account_balances/p1'), { amountPiasters: 0 }));
      await assertFails(setDoc(doc(as(u), 'invoices/i1'), { doctorId: 'd1' }));
    }
  });
  test('a patient cannot mark his or her own booking paid by writing the payment', async () => {
    await assertFails(setDoc(doc(as('p1'), 'payments/bk-pending'), { status: 'paid', doctorId: 'd1', branchId: 'b1', amountPiasters: 50000 }));
  });

  const r = (o = {}) => ({ paymentId: 'bk-conf', patientId: 'p1', amountPiasters: 50000, status: 'pending', ...o });
  test('a patient requests a refund for his or her own paid booking, as pending', async () => {
    await assertSucceeds(setDoc(doc(as('p1'), 'refund_requests/bk-conf'), r()));
  });
  test('a second request for the same payment is refused', async () => {
    await env.withSecurityRulesDisabled((c) => setDoc(doc(c.firestore(), 'refund_requests/bk-conf'), r()));
    await assertFails(setDoc(doc(as('p1'), 'refund_requests/bk-conf'), r({ amountPiasters: 100 })));
  });
  test('a patient cannot ask for a refund of another patient\'s payment', async () => {
    await assertFails(setDoc(doc(as('p2'), 'refund_requests/bk-conf'), r({ patientId: 'p2' })));
    await assertFails(setDoc(doc(as('p2'), 'refund_requests/bk-conf'), r()));
  });
  test('a refund request must name the patient, a paid payment, a sane amount and its own id', async () => {
    await assertFails(setDoc(doc(as('p1'), 'refund_requests/bk-conf'), r({ patientId: 'p2' })));
    await assertFails(setDoc(doc(as('p1'), 'refund_requests/bk-conf'), r({ status: 'processed' })));
    await assertFails(setDoc(doc(as('p1'), 'refund_requests/bk-conf'), r({ amountPiasters: 50001 })));
    await assertFails(setDoc(doc(as('p1'), 'refund_requests/bk-conf'), r({ amountPiasters: 0 })));
    await assertFails(setDoc(doc(as('p1'), 'refund_requests/bk-conf'), r({ amountPiasters: '500' })));
    await assertFails(setDoc(doc(as('p1'), 'refund_requests/r1'), r()));
    await assertFails(setDoc(doc(as('p1'), 'refund_requests/bk-unpaid'), r({ paymentId: 'bk-unpaid' })));
    await assertFails(setDoc(doc(as('p1'), 'refund_requests/bk-conf'), r({ extra: 1 })));
  });
  test('only a patient creates refund requests, and nobody but an administrator changes them', async () => {
    await assertFails(setDoc(doc(as('r1'), 'refund_requests/bk-conf'), r()));
    await env.withSecurityRulesDisabled((c) => setDoc(doc(c.firestore(), 'refund_requests/bk-conf'), r()));
    await assertFails(updateDoc(doc(as('p1'), 'refund_requests/bk-conf'), { status: 'processed' }));
    await assertSucceeds(updateDoc(doc(as('a1'), 'refund_requests/bk-conf'), { status: 'processed' }));
    await assertFails(getDoc(doc(as('p1'), 'refund_requests/bk-conf')));
  });
});

describe('payment reads', () => {
  test('a patient reads the payment of his or her own booking only', async () => {
    await assertSucceeds(getDoc(doc(as('p1'), 'payments/bk-conf')));
    await assertFails(getDoc(doc(as('p2'), 'payments/bk-conf')));
  });
  test('a doctor reads the payment of his or her own booking only', async () => {
    await assertSucceeds(getDoc(doc(as('d1'), 'payments/bk-conf')));
    await assertFails(getDoc(doc(as('d2'), 'payments/bk-conf')));
  });
  test('a missing payment of an own booking reads as not found; of another\'s booking it stays denied', async () => {
    const snap = await assertSucceeds(getDoc(doc(as('p1'), 'payments/bk-pending')));
    assert.equal(snap.exists(), false);
    await assertSucceeds(getDoc(doc(as('d1'), 'payments/bk-pending')));
    await assertFails(getDoc(doc(as('p2'), 'payments/bk-pending')));
  });
  test('receptionists and administrators read any payment; list queries are scoped', async () => {
    await assertSucceeds(getDoc(doc(as('r1'), 'payments/bk-conf')));
    await assertSucceeds(getDoc(doc(as('a1'), 'payments/bk-conf')));
    await assertSucceeds(getDocs(query(collection(as('r1'), 'payments'), where('branchId', '==', 'b1'))));
    await assertSucceeds(getDocs(query(collection(as('d1'), 'payments'), where('doctorId', '==', 'd1'))));
    await assertFails(getDocs(collection(as('d1'), 'payments')));
    await assertFails(getDocs(query(collection(as('d1'), 'payments'), where('doctorId', '==', 'd2'))));
    await assertFails(getDocs(collection(as('p1'), 'payments')));
  });
});

describe('daily report queries (ReportRepository.countForDay)', () => {
  const day = () => [where('slotStart', '>=', Timestamp.fromMillis(0)), where('slotStart', '<', later(10 * DAY))];
  test('a doctor counts only his or her own bookings and payments', async () => {
    const d1 = as('d1');
    await assertSucceeds(getCountFromServer(query(collection(d1, 'bookings'), where('branchId', 'in', ['b1']), where('doctorId', '==', 'd1'), ...day())));
    await assertSucceeds(getCountFromServer(query(collection(d1, 'payments'), where('branchId', 'in', ['b1']), where('doctorId', '==', 'd1'), where('status', '==', 'paid'))));
    await assertSucceeds(getCountFromServer(query(collection(d1, 'queue_entries'), where('queueId', 'in', ['d1_b1']), where('status', '==', 'done'))));
  });
  test('a doctor cannot count a whole branch or another doctor\'s bookings', async () => {
    const d1 = as('d1');
    await assertFails(getCountFromServer(query(collection(d1, 'bookings'), where('branchId', 'in', ['b1']), ...day())));
    await assertFails(getCountFromServer(query(collection(d1, 'bookings'), where('branchId', 'in', ['b1']), where('doctorId', '==', 'd2'), ...day())));
    await assertFails(getCountFromServer(query(collection(d1, 'payments'), where('branchId', 'in', ['b1']), where('status', '==', 'paid'))));
  });
  test('a receptionist counts a whole branch; a patient cannot', async () => {
    await assertSucceeds(getCountFromServer(query(collection(as('r1'), 'bookings'), where('branchId', '==', 'b1'), ...day())));
    await assertFails(getCountFromServer(query(collection(as('p1'), 'bookings'), where('branchId', 'in', ['b1']), ...day())));
  });
});

describe('missing documents', () => {
  test('a doctor\'s own grant id that does not exist reads as not found', async () => {
    const snap = await assertSucceeds(getDoc(doc(as('d2'), 'medical_file_access/d2_p1')));
    assert.equal(snap.exists(), false);
  });
  test('another doctor\'s grant ids stay unreachable, whether they exist or not', async () => {
    await assertFails(getDoc(doc(as('d2'), 'medical_file_access/d1_p1')));
    await assertFails(getDoc(doc(as('d2'), 'medical_file_access/d1_p9')));
  });
  test('a patient reads a grant about himself or herself only', async () => {
    await assertSucceeds(getDoc(doc(as('p1'), 'medical_file_access/d1_p1')));
    await assertFails(getDoc(doc(as('p2'), 'medical_file_access/d1_p1')));
    await assertFails(getDoc(doc(as('p2'), 'medical_file_access/d1_p9')));
  });
  test('a doctor without a grant gets "no access" for the existence check, then is refused the file', async () => {
    assert.equal((await assertSucceeds(getDoc(doc(as('d2'), 'medical_file_access/d2_p1')))).exists(), false);
    await assertFails(getDoc(doc(as('d2'), 'medical_files/p1')));
  });
  test('a visit that does not exist reads as not found; existing visits stay private', async () => {
    assert.equal((await assertSucceeds(getDoc(doc(as('d1'), 'visits/none')))).exists(), false);
    await assertFails(getDoc(doc(as('d2'), 'visits/v1')));
    await assertFails(getDoc(doc(as('p2'), 'visits/v1')));
  });
  test('grant and visit lists are limited to the caller\'s own', async () => {
    await assertSucceeds(getDocs(query(collection(as('d1'), 'medical_file_access'), where('doctorId', '==', 'd1'))));
    await assertFails(getDocs(collection(as('d1'), 'medical_file_access')));
    await assertFails(getDocs(query(collection(as('d1'), 'medical_file_access'), where('doctorId', '==', 'd2'))));
    await assertSucceeds(getDocs(query(collection(as('p1'), 'visits'), where('patientId', '==', 'p1'))));
    await assertFails(getDocs(collection(as('d1'), 'visits')));
  });
});

describe('receptionist branch scope (FR-116)', () => {
  test('a receptionist reads bookings and payments of his or her own branch only', async () => {
    await assertSucceeds(getDoc(doc(as('r1'), 'bookings/bk-conf')));
    await assertSucceeds(getDoc(doc(as('r1'), 'payments/bk-conf')));
    for (const u of ['r2', 'r0']) {
      await assertFails(getDoc(doc(as(u), 'bookings/bk-conf')));
      await assertFails(getDoc(doc(as(u), 'payments/bk-conf')));
    }
  });
  test('an unprovisioned receptionist (no branches) and an administrator', async () => {
    await assertFails(updateDoc(doc(as('r0'), 'bookings/bk-clinic'), { status: 'confirmed' }));
    await assertSucceeds(getDoc(doc(as('a1'), 'bookings/bk-conf')));
  });
  test('list queries of a receptionist are limited to a branch of his or hers', async () => {
    const bookings = (uid) => collection(as(uid), 'bookings');
    await assertSucceeds(getDocs(query(bookings('r1'), where('branchId', '==', 'b1'))));
    await assertFails(getDocs(query(bookings('r1'), where('branchId', '==', 'b2'))));
    await assertFails(getDocs(query(bookings('r2'), where('branchId', '==', 'b1'))));
    await assertFails(getDocs(bookings('r1')));
    await assertFails(getDocs(collection(as('r1'), 'payments')));
  });
  test('a receptionist of another branch cannot confirm or cancel a booking there', async () => {
    await assertSucceeds(updateDoc(doc(as('r1'), 'bookings/bk-clinic'), { status: 'confirmed' }));
    await assertFails(updateDoc(doc(as('r2'), 'bookings/bk-clinic'), { status: 'confirmed' }));
    await assertFails(updateDoc(doc(as('r2'), 'bookings/bk-conf'), { status: 'cancelled' }));
  });
  test('a receptionist of another branch cannot create a reception booking or hold a slot there', async () => {
    const data = newBooking({ patientId: 'p2', source: 'reception', slotId: 'slotFreeRec' });
    await assertFails(hold(as('r2'), 'n1', data, 'slotFreeRec'));
    await assertSucceeds(hold(as('r1'), 'n1', data, 'slotFreeRec'));
  });
  test('a receptionist of another branch cannot touch the queue there', async () => {
    const entry = { queueId: 'd1_b1', branchId: 'b1', patientId: 'p1', queueType: 'regular', status: 'waiting', checkedInAt: serverTimestamp(), calledAt: null };
    await assertFails(updateDoc(doc(as('r2'), 'queue_entries/bk-wait'), { queueType: 'priority' }));
    await assertFails(updateDoc(doc(as('r2'), 'queue_entries/bk-late'), { status: 'waiting', checkedInAt: serverTimestamp() }));
    await assertFails(setDoc(doc(as('r2'), 'queue_entries/bk-conf'), entry));
    await assertSucceeds(setDoc(doc(as('r1'), 'queue_entries/bk-conf'), entry));
  });
});

// ---------------------------------------------------------------- Phase 3 patient screens

describe('rating name and date', () => {
  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'visits/vDone'), { bookingId: 'bk-conf', patientId: 'p1', doctorId: 'd1', status: 'completed' });
    });
  });
  const r = (o = {}) => ({ doctorId: 'd1', patientId: 'p1', score: 4, comment: 'Good', patientName: 'Sara M.', createdAt: serverTimestamp(), ...o });
  test('a rating may carry a short display name and the server time', async () => {
    await assertSucceeds(setDoc(doc(as('p1'), 'ratings/vDone'), r(), { merge: true }));
  });
  test('a forged date, a long name or other extra fields are refused', async () => {
    await assertFails(setDoc(doc(as('p1'), 'ratings/vDone'), r({ createdAt: Timestamp.fromMillis(0) }), { merge: true }));
    await assertFails(setDoc(doc(as('p1'), 'ratings/vDone'), r({ patientName: 'x'.repeat(41) }), { merge: true }));
    await assertFails(setDoc(doc(as('p1'), 'ratings/vDone'), r({ verified: true }), { merge: true }));
  });
});

describe('ratings (FR-108 to FR-110)', () => {
  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'visits/vDone'), { bookingId: 'bk-conf', patientId: 'p1', doctorId: 'd1', status: 'completed' });
    });
  });
  const rating = (o = {}) => ({ doctorId: 'd1', patientId: 'p1', score: 5, comment: 'Great', ...o });
  test('a patient rates his or her own completed visit, and can change the rating', async () => {
    await assertSucceeds(setDoc(doc(as('p1'), 'ratings/vDone'), rating(), { merge: true }));
    await assertSucceeds(setDoc(doc(as('p1'), 'ratings/vDone'), rating({ score: 3 }), { merge: true }));
  });
  test('a rating needs a completed visit of this patient with this doctor', async () => {
    await assertFails(setDoc(doc(as('p1'), 'ratings/v1'), rating())); // visit still open
    await assertFails(setDoc(doc(as('p2'), 'ratings/vDone'), rating({ patientId: 'p2' }))); // not his visit
    await assertFails(setDoc(doc(as('p1'), 'ratings/vDone'), rating({ doctorId: 'd2' }))); // other doctor
    await assertFails(setDoc(doc(as('p1'), 'ratings/nope'), rating())); // no such visit
  });
  test('the score is 1 to 5, the fields are fixed, and only a patient rates', async () => {
    await assertFails(setDoc(doc(as('p1'), 'ratings/vDone'), rating({ score: 0 })));
    await assertFails(setDoc(doc(as('p1'), 'ratings/vDone'), rating({ score: 6 })));
    await assertFails(setDoc(doc(as('p1'), 'ratings/vDone'), rating({ score: 4.5 })));
    await assertFails(setDoc(doc(as('p1'), 'ratings/vDone'), rating({ extra: 1 })));
    await assertFails(setDoc(doc(as('p1'), 'ratings/vDone'), rating({ comment: 'x'.repeat(501) })));
    await assertFails(setDoc(doc(as('d1'), 'ratings/vDone'), rating({ patientId: 'd1' })));
  });
  test('everyone signed in reads ratings; nobody deletes one', async () => {
    await assertSucceeds(setDoc(doc(as('p1'), 'ratings/vDone'), rating()));
    await assertSucceeds(getDocs(query(collection(as('p2'), 'ratings'), where('doctorId', '==', 'd1'))));
    await assertFails(getDocs(collection(anon(), 'ratings')));
    await assertFails(deleteDoc(doc(as('p1'), 'ratings/vDone')));
  });
});

describe('notifications (Flow 7)', () => {
  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, 'notifications/n1'), { userId: 'p1', type: 'appointment_confirmed', read: false, createdAt: now() });
      await setDoc(doc(db, 'notifications/n2'), { userId: 'p2', type: 'appointment_confirmed', read: false, createdAt: now() });
    });
  });
  test('a patient reads only his or her own notifications', async () => {
    await assertSucceeds(getDoc(doc(as('p1'), 'notifications/n1')));
    await assertFails(getDoc(doc(as('p1'), 'notifications/n2')));
    await assertSucceeds(getDocs(query(collection(as('p1'), 'notifications'), where('userId', '==', 'p1'))));
    await assertFails(getDocs(collection(as('p1'), 'notifications')));
  });
  test('the owner can only mark a notification as read', async () => {
    await assertSucceeds(updateDoc(doc(as('p1'), 'notifications/n1'), { read: true }));
    await assertFails(updateDoc(doc(as('p1'), 'notifications/n1'), { read: false }));
    await assertFails(updateDoc(doc(as('p1'), 'notifications/n1'), { read: true, userId: 'p2' }));
    await assertFails(updateDoc(doc(as('p2'), 'notifications/n1'), { read: true }));
  });
  test('no client creates or deletes a notification', async () => {
    await assertFails(setDoc(doc(as('p1'), 'notifications/n3'), { userId: 'p1', type: 'offer', read: false, createdAt: now() }));
    await assertFails(setDoc(doc(as('a1'), 'notifications/n3'), { userId: 'p1', type: 'offer', read: false, createdAt: now() }));
    await assertFails(deleteDoc(doc(as('p1'), 'notifications/n1')));
  });
});

describe('rewards points cannot be set by the user', () => {
  test('a user cannot write rewardPoints on his or her own profile, nor register with them', async () => {
    await assertFails(updateDoc(doc(as('p1'), 'users/p1'), { rewardPoints: 99999 }));
    await assertFails(setDoc(doc(as('newUser'), 'users/newUser'), { role: 'patient', rewardPoints: 500 }));
    await assertSucceeds(updateDoc(doc(as('p1'), 'users/p1'), { bloodType: 'A+', age: 30 }));
  });
});

describe('priority requests (Flow 5; FR-070, FR-083)', () => {
  const req = (o = {}) => ({
    bookingId: 'bk-conf', patientId: 'p1', doctorId: 'd1', branchId: 'b1', condition: 'Sudden Weakness',
    description: 'since this morning', status: 'received', createdAt: serverTimestamp(), ...o,
  });
  test('a patient sends a request for a confirmed booking of his or her own', async () => {
    await assertSucceeds(setDoc(doc(as('p1'), 'priority_requests/bk-conf'), req()));
  });
  test('refused: someone else\'s booking, an unconfirmed booking, a forged status or time, extra fields', async () => {
    await assertFails(setDoc(doc(as('p2'), 'priority_requests/bk-conf'), req({ patientId: 'p2' })));
    await assertFails(setDoc(doc(as('p1'), 'priority_requests/bk-pending'), req({ bookingId: 'bk-pending' })));
    await assertFails(setDoc(doc(as('p1'), 'priority_requests/bk-conf'), req({ status: 'prioritized' })));
    await assertFails(setDoc(doc(as('p1'), 'priority_requests/bk-conf'), req({ createdAt: Timestamp.now() })));
    await assertFails(setDoc(doc(as('p1'), 'priority_requests/bk-conf'), req({ queueType: 'priority' })));
    await assertFails(setDoc(doc(as('p1'), 'priority_requests/bk-conf'), req({ doctorId: 'd2' })));
    await assertFails(setDoc(doc(as('p1'), 'priority_requests/bk-conf'), req({ condition: '' })));
    await assertFails(setDoc(doc(as('p1'), 'priority_requests/bk-conf'), req({ description: 'x'.repeat(501) })));
    await assertFails(setDoc(doc(as('d1'), 'priority_requests/bk-conf'), req({ patientId: 'd1' })));
  });
  test('the patient, the doctor and the receptionist of the branch read it; others do not', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'priority_requests/bk-conf'), { ...req(), createdAt: now() });
    });
    await assertSucceeds(getDoc(doc(as('p1'), 'priority_requests/bk-conf')));
    await assertSucceeds(getDoc(doc(as('d1'), 'priority_requests/bk-conf')));
    await assertSucceeds(getDoc(doc(as('r1'), 'priority_requests/bk-conf')));
    await assertFails(getDoc(doc(as('p2'), 'priority_requests/bk-conf')));
    await assertFails(getDoc(doc(as('r2'), 'priority_requests/bk-conf')));
    await assertFails(getDoc(doc(as('d2'), 'priority_requests/bk-conf')));
  });
  test('a missing request reads as not found for its patient (no permission error)', async () => {
    await assertSucceeds(getDoc(doc(as('p1'), 'priority_requests/none')));
  });
  test('the clinic records what happened; the patient cannot change it', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'priority_requests/bk-conf'), { ...req(), createdAt: now() });
    });
    await assertSucceeds(updateDoc(doc(as('r1'), 'priority_requests/bk-conf'), { status: 'doctorNotified', updatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(doc(as('d1'), 'priority_requests/bk-conf'), { status: 'prioritized', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(as('r2'), 'priority_requests/bk-conf'), { status: 'prioritized', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(as('p1'), 'priority_requests/bk-conf'), { status: 'prioritized', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(as('r1'), 'priority_requests/bk-conf'), { status: 'received', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(as('r1'), 'priority_requests/bk-conf'), { condition: 'x', updatedAt: serverTimestamp() }));
    await assertFails(deleteDoc(doc(as('r1'), 'priority_requests/bk-conf')));
  });
});

describe('push tokens and leave alerts', () => {
  const alert = (o = {}) => ({ patientId: 'p1', queueId: 'd1_b1', travelMinutes: 20, sent: false, updatedAt: serverTimestamp(), ...o });
  test('a user registers and removes only his or her own device token', async () => {
    await assertSucceeds(setDoc(doc(as('p1'), 'users/p1/fcm_tokens/tokA'), { createdAt: serverTimestamp() }));
    await assertFails(setDoc(doc(as('p2'), 'users/p1/fcm_tokens/tokB'), { createdAt: serverTimestamp() }));
    await assertFails(setDoc(doc(as('p1'), 'users/p1/fcm_tokens/tokC'), { createdAt: serverTimestamp(), extra: 1 }));
    await assertFails(setDoc(doc(as('p1'), 'users/p1/fcm_tokens/tokD'), { createdAt: now() }));
    await assertFails(getDoc(doc(as('p2'), 'users/p1/fcm_tokens/tokA')));
    await assertSucceeds(deleteDoc(doc(as('p1'), 'users/p1/fcm_tokens/tokA')));
  });
  test('a patient sets the leave alert of his or her own booking with the trip time only', async () => {
    await assertSucceeds(setDoc(doc(as('p1'), 'leave_alerts/bk-conf'), alert()));
    await assertSucceeds(setDoc(doc(as('p1'), 'leave_alerts/bk-conf'), alert({ travelMinutes: 35 })));
  });
  test('refused: another patient\'s booking, forged sent, bad trip time, location or extra fields', async () => {
    await assertFails(setDoc(doc(as('p2'), 'leave_alerts/bk-conf'), alert({ patientId: 'p2' })));
    await assertFails(setDoc(doc(as('p1'), 'leave_alerts/bk-conf'), alert({ sent: true })));
    await assertFails(setDoc(doc(as('p1'), 'leave_alerts/bk-conf'), alert({ travelMinutes: -1 })));
    await assertFails(setDoc(doc(as('p1'), 'leave_alerts/bk-conf'), alert({ travelMinutes: 241 })));
    await assertFails(setDoc(doc(as('p1'), 'leave_alerts/bk-conf'), alert({ travelMinutes: 12.5 })));
    await assertFails(setDoc(doc(as('p1'), 'leave_alerts/bk-conf'), alert({ lat: 31.2, lng: 29.9 })));
    await assertFails(setDoc(doc(as('p1'), 'leave_alerts/bk-conf'), alert({ updatedAt: now() })));
    await assertFails(setDoc(doc(as('d1'), 'leave_alerts/bk-conf'), alert({ patientId: 'd1' })));
  });
  test('only the owner reads or deletes it', async () => {
    await assertSucceeds(setDoc(doc(as('p1'), 'leave_alerts/bk-conf'), alert()));
    await assertSucceeds(getDoc(doc(as('p1'), 'leave_alerts/bk-conf')));
    await assertFails(getDoc(doc(as('p2'), 'leave_alerts/bk-conf')));
    await assertFails(deleteDoc(doc(as('p2'), 'leave_alerts/bk-conf')));
    await assertSucceeds(deleteDoc(doc(as('p1'), 'leave_alerts/bk-conf')));
  });
});
