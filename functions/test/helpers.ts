import { createHmac } from 'node:crypto';
import type { Actor, Deps, Doc } from '../src/store.ts';
import { MemoryStore } from './memoryStore.ts';

export const NOW = new Date('2026-12-07T10:00:00Z');
export const minutes = (m: number): Date => new Date(NOW.getTime() + m * 60_000);
export const SECRET = 'test-secret';

export const patient = (uid = 'p1'): Actor => ({ uid, role: 'patient', branchIds: [] });
export const receptionist = (branchIds = ['b1']): Actor => ({ uid: 'r1', role: 'receptionist', branchIds });
export const admin = (): Actor => ({ uid: 'a1', role: 'administrator', branchIds: [] });
export const doctor = (uid = 'd1'): Actor => ({ uid, role: 'doctor', branchIds: [] });

export function setup(): { store: MemoryStore; deps: Deps } {
  const store = new MemoryStore();
  store.seed('doctors/d1', { verificationStatus: 'approved', consultationFeePiasters: 50000 });
  return { store, deps: { store, now: () => NOW } };
}

/** A booking holding its slot, started `heldMinutesAgo` ago. */
export function seedHeld(store: MemoryStore, id = 'bk1', o: Doc = {}, slotOverride: Doc = {}): void {
  store.seed(`bookings/${id}`, {
    patientId: 'p1', doctorId: 'd1', branchId: 'b1', slotId: `slot-${id}`, slotStart: minutes(60 * 48),
    status: 'paymentPending', source: 'app', heldAt: minutes(-1), intake: {}, ...o,
  });
  store.seed(`slots/slot-${id}`, { doctorId: 'd1', branchId: 'b1', status: 'held', bookingId: id, ...slotOverride });
}

export function seedPendingPayment(store: MemoryStore, id = 'bk1', o: Doc = {}): void {
  store.seed(`payments/${id}`, {
    bookingId: id, doctorId: 'd1', branchId: 'b1', amountPiasters: 50000, method: 'online',
    status: 'pending', reference: 'ref-1', attempt: 1, ...o,
  });
}

export const sign = (body: string, secret = SECRET): string =>
  createHmac('sha256', secret).update(body, 'utf8').digest('hex');

export const event = (o: Record<string, unknown> = {}): string =>
  JSON.stringify({ eventId: 'ev1', bookingId: 'bk1', status: 'paid', amountPiasters: 50000, reference: 'ref-1', ...o });

export const auditActions = (store: MemoryStore): string[] =>
  [...store.docs].filter(([p]) => p.startsWith('audit_logs/')).map(([, d]) => d.action as string);
