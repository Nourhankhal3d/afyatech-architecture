// Cloud Functions entry point (Firebase Functions v2, Node 22). Wiring only: every rule lives in
// the modules imported here and is covered by test/*.test.ts. NOT compiled or deployed yet.
import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { getMessaging } from 'firebase-admin/messaging';
import { defineSecret } from 'firebase-functions/params';
import { onDocumentUpdated } from 'firebase-functions/v2/firestore';
import { HttpsError, onCall, onRequest } from 'firebase-functions/v2/https';
import type { CallableRequest } from 'firebase-functions/v2/https';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { payWithBalance } from './balance.ts';
import { confirmPayAtClinic, releaseExpiredHolds } from './booking.ts';
import { FirestoreStore, fromFirestore } from './firestoreStore.ts';
import type { PaymentGateway } from './gateway.ts';
import { auditVerificationChange, revokeGrantOnVisitCompleted } from './grants.ts';
import { handlePaymentCallback, recordClinicPayment, startOnlinePayment } from './payments.ts';
import { loadModel, sendLeaveAlerts } from './leaveAlerts.ts';
import type { Push } from './leaveAlerts.ts';
import { markNoShows, rejoinLatePatient } from './queue.ts';
import { creditOnCancellation, processRefund } from './refunds.ts';
import { awardBookingPoints } from './rewards.ts';
import { dailyReport } from './report.ts';
import { provisionReceptionist } from './staff.ts';
import { BackendError } from './store.ts';
import type { Actor, Deps, Doc } from './store.ts';

initializeApp();
const db = getFirestore();
const deps = (): Deps => ({ store: new FirestoreStore(db), now: () => new Date() });

// Region: the hosting region of medical data is still an open decision (Phase 1 report, C-3).
const region = 'europe-west1';

// Shared secret for the payment callback signature. Set with `firebase functions:secrets:set
// PAYMENT_WEBHOOK_SECRET`; never commit it.
const WEBHOOK_SECRET = defineSecret('PAYMENT_WEBHOOK_SECRET');

/** The concrete gateway is not chosen yet (it needs a merchant account and secrets). */
function getGateway(): PaymentGateway {
  throw new HttpsError('failed-precondition', 'No payment gateway is configured yet');
}

/** Run a core operation and turn its BackendError into the matching HttpsError. */
async function guard<T>(fn: () => Promise<T>): Promise<T> {
  try {
    return await fn();
  } catch (e) {
    if (e instanceof BackendError) throw new HttpsError(e.code, e.message);
    throw e;
  }
}

/** The caller, with the role and branches taken from users/{uid} (the server's record), never from the request. */
async function actorOf(request: CallableRequest): Promise<Actor> {
  if (request.auth === undefined) throw new HttpsError('unauthenticated', 'Sign in first');
  const u = await new FirestoreStore(db).get(`users/${request.auth.uid}`);
  if (u === undefined || typeof u.role !== 'string') throw new HttpsError('permission-denied', 'No role');
  const branchIds = Array.isArray(u.branchIds) ? u.branchIds.filter((b): b is string => typeof b === 'string') : [];
  return { uid: request.auth.uid, role: u.role.toLowerCase(), branchIds };
}

const str = (request: CallableRequest, key: string): string => {
  const v = (request.data as Record<string, unknown> | undefined)?.[key];
  if (typeof v !== 'string' || v === '' || v.includes('/')) throw new HttpsError('invalid-argument', `${key} is required`);
  return v;
};

// ---------------------------------------------------------------- HTTP and callable

/** Op 1 and 3. The gateway adapter must map its payload and signature header to the normalized
 *  event in payments.ts; the header name below is a placeholder until a gateway is chosen. */
export const paymentWebhook = onRequest({ region, secrets: [WEBHOOK_SECRET] }, async (req, res) => {
  if (req.method !== 'POST') { res.status(405).send('method not allowed'); return; }
  const signature = req.get('x-signature') ?? '';
  const r = await handlePaymentCallback(deps(), WEBHOOK_SECRET.value(), req.rawBody.toString('utf8'), signature);
  res.status(r.http).json({ result: r.result });
});

export const startPayment = onCall({ region }, async (request) => guard(async () => {
  const actor = await actorOf(request);
  const s = await startOnlinePayment(deps(), getGateway(), actor, str(request, 'bookingId'));
  return { reference: s.reference, checkoutUrl: s.checkoutUrl };
}));

export const payWithBalanceFn = onCall({ region }, async (request) => guard(async () => {
  const r = await payWithBalance(deps(), await actorOf(request), str(request, 'bookingId'));
  return { status: r.status, balancePiasters: r.balancePiasters };
}));

export const choosePayAtClinic = onCall({ region }, async (request) => guard(async () => {
  await confirmPayAtClinic(deps(), await actorOf(request), str(request, 'bookingId'));
  return { ok: true };
}));

export const recordClinicPaymentFn = onCall({ region }, async (request) => guard(async () => {
  await recordClinicPayment(deps(), await actorOf(request), str(request, 'bookingId'));
  return { ok: true };
}));

export const processRefundFn = onCall({ region }, async (request) => guard(async () => {
  await processRefund(deps(), getGateway(), await actorOf(request), str(request, 'refundId'));
  return { ok: true };
}));

export const rejoinLate = onCall({ region }, async (request) => guard(async () => {
  const present = (request.data as Record<string, unknown> | undefined)?.presentAtClinic === true;
  await rejoinLatePatient(deps(), await actorOf(request), str(request, 'entryId'), present);
  return { ok: true };
}));

export const provisionReceptionistFn = onCall({ region }, async (request) => guard(async () => {
  const auth = getAuth();
  const branchIds = (request.data as Record<string, unknown> | undefined)?.branchIds;
  return provisionReceptionist(deps(), {
    async getUserByEmail(email) {
      try { return { uid: (await auth.getUserByEmail(email)).uid }; } catch { return undefined; }
    },
    setCustomClaims: (uid, claims) => auth.setCustomUserClaims(uid, claims),
  }, await actorOf(request), str(request, 'email'), branchIds as string[]);
}));

export const getDailyReport = onCall({ region }, async (request) => guard(async () => {
  const data = (request.data ?? {}) as Record<string, unknown>;
  const offset = typeof data.utcOffsetMinutes === 'number' ? data.utcOffsetMinutes : undefined;
  return dailyReport(deps(), await actorOf(request), {
    day: str(request, 'day'), branchIds: data.branchIds as string[],
    ...(offset === undefined ? {} : { utcOffsetMinutes: offset }),
  });
}));

// ---------------------------------------------------------------- schedules (op 6, 9)

export const expireHolds = onSchedule({ region, schedule: 'every 1 minutes' }, async () => {
  await releaseExpiredHolds(deps());
});

export const flagNoShows = onSchedule({ region, schedule: 'every 5 minutes' }, async () => {
  await markNoShows(deps());
});

const fcmPush: Push = async (tokens, message) => {
  const res = await getMessaging().sendEachForMulticast({
    tokens,
    notification: { title: message.title, body: message.body },
    data: message.data,
  });
  return tokens.filter((_, i) => {
    const code = res.responses[i]?.error?.code;
    return code === 'messaging/registration-token-not-registered' || code === 'messaging/invalid-registration-token';
  });
};

/** "Time to leave" push: re-predicts every waiting patient's turn from the live queue. */
export const leaveAlertsJob = onSchedule({ region, schedule: 'every 1 minutes' }, async () => {
  await sendLeaveAlerts(deps(), loadModel(), fcmPush);
});

// ---------------------------------------------------------------- triggers (op 7, 10, 11)

const changed = (e: { data?: { before: { data(): unknown }; after: { data(): unknown } } }): { before: Doc; after: Doc } | undefined => {
  if (e.data === undefined) return undefined;
  return { before: fromFirestore(e.data.before.data()) as Doc, after: fromFirestore(e.data.after.data()) as Doc };
};

export const onBookingCancelled = onDocumentUpdated({ region, document: 'bookings/{id}' }, async (event) => {
  const c = changed(event);
  if (c !== undefined && c.before.status !== 'cancelled' && c.after.status === 'cancelled') {
    await creditOnCancellation(deps(), event.params.id);
  }
});

export const onBookingConfirmed = onDocumentUpdated({ region, document: 'bookings/{id}' }, async (event) => {
  const c = changed(event);
  if (c !== undefined && c.before.status !== 'confirmed' && c.after.status === 'confirmed') {
    await awardBookingPoints(deps(), event.params.id);
  }
});

export const onVisitUpdated = onDocumentUpdated({ region, document: 'visits/{id}' }, async (event) => {
  const c = changed(event);
  if (c !== undefined) await revokeGrantOnVisitCompleted(deps(), event.params.id, c.before, c.after);
});

export const onDoctorUpdated = onDocumentUpdated({ region, document: 'doctors/{id}' }, async (event) => {
  const c = changed(event);
  if (c !== undefined) await auditVerificationChange(deps(), event.params.id, c.before, c.after);
});
