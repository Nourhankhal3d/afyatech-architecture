import { readFileSync } from 'node:fs';
import type { Deps, Doc } from './store.ts';
import { asDate, num } from './store.ts';

// "Time to leave" push notification. The app keeps the patient's location on the device and only
// stores how long the trip takes (`leave_alerts/{bookingId}.travelMinutes`). Every minute a
// scheduled function re-reads the live queue, predicts the wait with the same trained model the
// app shows (ml/train.py), and sends the push when the optimistic (25th percentile) wait has
// shrunk to the trip time plus a buffer.

export const LEAVE_BUFFER_MIN = 10;
const STALE_MS = 12 * 3_600_000;

interface Tree { l: number[]; r: number[]; f: number[]; t: number[]; v: number[] }
interface Booster { init: number; lr: number; trees: Tree[] }
export interface WaitModel { models: Record<'p25' | 'p50' | 'p75', Booster>; golden: Array<Record<string, number[] | number>> }

export function loadModel(path: URL = new URL('../model/wait_model.json', import.meta.url)): WaitModel {
  return JSON.parse(readFileSync(path, 'utf8')) as WaitModel;
}

export function boost(b: Booster, x: number[]): number {
  let s = b.init;
  for (const t of b.trees) {
    let n = 0;
    while (t.l[n] !== -1) n = x[t.f[n]!]! <= t.t[n]! ? t.l[n]! : t.r[n]!;
    s += b.lr * t.v[n]!;
  }
  return s;
}

export function predictWait(m: WaitModel, x: number[]): { p25: number; p50: number; p75: number } {
  const p25 = Math.max(0, boost(m.models.p25, x));
  const p50 = Math.max(p25, boost(m.models.p50, x));
  const p75 = Math.max(p50, boost(m.models.p75, x));
  return { p25, p50, p75 };
}

type Entry = { id: string; data: Doc };

/** Same features, same order and same rules as WaitFeatures.from in the Flutter app. */
export function waitFeatures(myId: string, all: Entry[], now: Date, tz = 'Africa/Cairo'): number[] | undefined {
  const local = (d: Date): { day: string; hour: number; weekday: number } => {
    const p = Object.fromEntries(
      new Intl.DateTimeFormat('en-GB', { timeZone: tz, hour12: false, weekday: 'short', year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit' })
        .formatToParts(d).map((x) => [x.type, x.value]),
    );
    const wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'].indexOf(p.weekday!);
    return { day: `${p.year}-${p.month}-${p.day}`, hour: (Number(p.hour) % 24) + Number(p.minute) / 60, weekday: wd };
  };
  const nowL = local(now);
  const waiting = all.filter((e) => e.data.status === 'waiting').sort((a, b) => {
    if (a.data.queueType !== b.data.queueType) return a.data.queueType === 'priority' ? -1 : 1;
    return (asDate(a.data.checkedInAt)?.getTime() ?? 0) - (asDate(b.data.checkedInAt)?.getTime() ?? 0);
  });
  const i = waiting.findIndex((e) => e.id === myId);
  if (i < 0) return undefined;
  const today = (d: Date): boolean => local(d).day === nowL.day;
  const calls = all.map((e) => asDate(e.data.calledAt)).filter((d): d is Date => d !== undefined && today(d) && d.getTime() <= now.getTime())
    .sort((a, b) => a.getTime() - b.getTime());
  const gaps: number[] = [];
  for (let k = 0; k + 1 < calls.length; k++) gaps.push(Math.min(90, Math.max(0, (calls[k + 1]!.getTime() - calls[k]!.getTime()) / 60_000)));
  const recent = gaps.slice(-5);
  const checkedIn = all.map((e) => asDate(e.data.checkedInAt)).filter((d): d is Date => d !== undefined && today(d));
  const firstIn = checkedIn.length === 0 ? undefined : new Date(Math.min(...checkedIn.map((d) => d.getTime())));
  const anchor = calls.length > 0 ? calls[calls.length - 1]! : (firstIn ?? now);
  const mean = recent.length === 0 ? 15 : recent.reduce((a, b) => a + b, 0) / recent.length;
  return [
    i,
    waiting.slice(0, i).filter((e) => e.data.queueType === 'priority').length,
    calls.length,
    mean,
    recent.length === 0 ? 15 : recent[recent.length - 1]!,
    Math.min(120, Math.max(0, (now.getTime() - anchor.getTime()) / 60_000)),
    nowL.hour,
    nowL.weekday,
  ];
}

/** Sends to every token; returns the tokens FCM says are no longer valid. */
export type Push = (tokens: string[], message: { title: string; body: string; data: Record<string, string> }) => Promise<string[]>;

/** One pass of the scheduled job. Returns how many alerts were sent. */
export async function sendLeaveAlerts(
  { store, now }: Deps, model: WaitModel, push: Push, limit = 200,
): Promise<number> {
  const alerts = await store.query('leave_alerts', [{ field: 'sent', op: '==', value: false }], limit);
  let sent = 0;
  for (const { id, data: a } of alerts) {
    const patientId = a.patientId, queueId = a.queueId, trip = num(a.travelMinutes);
    const updated = asDate(a.updatedAt);
    if (typeof patientId !== 'string' || typeof queueId !== 'string' || !Number.isFinite(trip)
      || (updated !== undefined && now().getTime() - updated.getTime() > STALE_MS)) {
      await store.runTransaction(async (tx) => { tx.merge(`leave_alerts/${id}`, { sent: true, reason: 'stale' }); });
      continue;
    }
    const entries = await store.query('queue_entries', [{ field: 'queueId', op: '==', value: queueId }], 500);
    const mine = entries.find((e) => e.id === id);
    if (mine === undefined || mine.data.status !== 'waiting') {
      if (mine !== undefined) {
        await store.runTransaction(async (tx) => { tx.merge(`leave_alerts/${id}`, { sent: true, reason: String(mine.data.status) }); });
      }
      continue;
    }
    const x = waitFeatures(id, entries, now());
    if (x === undefined) continue;
    const wait = predictWait(model, x);
    if (wait.p25 - trip - LEAVE_BUFFER_MIN > 0) continue; // not yet time to leave

    // Claim first, so two overlapping runs never send twice.
    const claimed = await store.runTransaction(async (tx) => {
      const cur = await tx.get(`leave_alerts/${id}`);
      if (cur === undefined || cur.sent !== false) return false;
      tx.merge(`leave_alerts/${id}`, { sent: true, sentAt: now() });
      tx.set(`notifications/${id}_leave`, { userId: patientId, type: 'leave_now', bookingId: id, read: false, createdAt: now() });
      return true;
    });
    if (!claimed) continue;
    const tokens = (await store.query(`users/${patientId}/fcm_tokens`, [])).map((t) => t.id);
    if (tokens.length > 0) {
      const dead = await push(tokens, {
        title: 'Time to leave',
        body: `Leave now to reach the clinic for your turn (about ${Math.round(wait.p50)} min).`,
        data: { type: 'leave_now', bookingId: id },
      });
      if (dead.length > 0) {
        await store.runTransaction(async (tx) => { for (const t of dead) tx.delete(`users/${patientId}/fcm_tokens/${t}`); });
      }
    }
    sent++;
  }
  return sent;
}
