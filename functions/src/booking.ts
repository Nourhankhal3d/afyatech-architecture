import { audit, SYSTEM } from './audit.ts';
import type { Actor, Deps, Doc, Tx } from './store.ts';
import { asDate, BackendError, DELETE } from './store.ts';

// Booking operations that clients may not do (docs/PHASE2_SERVER_OPERATIONS.md: 1, 2, 6).

/** A hold lasts this long after the server stamped `heldAt` (BookingService.holdDuration, REL-2). */
export const HOLD_MS = 5 * 60_000;

export const bookingPath = (id: string): string => `bookings/${id}`;
export const slotPath = (id: string): string => `slots/${id}`;
export const paymentPath = (id: string): string => `payments/${id}`;

/** paymentPending -> confirmed and the slot held -> booked. Returns false if the slot is not held by this booking. */
export function confirmInTx(tx: Tx, bookingId: string, booking: Doc, slot: Doc | undefined): boolean {
  if (slot === undefined || slot.status !== 'held' || slot.bookingId !== bookingId) return false;
  tx.update(bookingPath(bookingId), { status: 'confirmed' });
  tx.update(slotPath(booking.slotId as string), { status: 'booked' });
  return true;
}

export function isHoldActive(booking: Doc, now: Date): boolean {
  const heldAt = asDate(booking.heldAt);
  return heldAt !== undefined && heldAt.getTime() + HOLD_MS > now.getTime();
}

/** Receptionist branch scope (FR-116). Administrators are not branch-limited. */
export function assertBranch(actor: Actor, branchId: string): void {
  if (actor.role === 'administrator') return;
  if (actor.role === 'receptionist' && actor.branchIds.includes(branchId)) return;
  throw new BackendError('permission-denied', 'Not allowed for this branch');
}

/**
 * Op 2 (FR-041, FR-045): a patient (or a receptionist of the branch) chooses payment at the
 * clinic. The booking is confirmed and an unpaid 'clinic' payment record is created; it becomes
 * paid only when a receptionist records it (recordClinicPayment). The patient cannot do this
 * for another patient's booking, and not after the hold expired.
 */
export async function confirmPayAtClinic({ store, now }: Deps, actor: Actor, bookingId: string): Promise<void> {
  const auditId = store.newId('audit_logs');
  await store.runTransaction(async (tx) => {
    const booking = await tx.get(bookingPath(bookingId));
    if (booking === undefined) throw new BackendError('not-found', 'Booking not found');
    if (actor.role === 'patient') {
      if (booking.patientId !== actor.uid) throw new BackendError('permission-denied', 'Not your booking');
    } else {
      assertBranch(actor, booking.branchId as string);
    }
    if (booking.status === 'confirmed') return; // idempotent
    if (booking.status !== 'paymentPending') throw new BackendError('failed-precondition', 'Booking cannot be confirmed');
    if (!isHoldActive(booking, now()) && booking.source !== 'reception') {
      throw new BackendError('failed-precondition', 'The hold has expired');
    }
    const doctor = await tx.get(`doctors/${booking.doctorId as string}`);
    if (doctor?.paymentPolicy === 'online_only') {
      throw new BackendError('failed-precondition', 'This doctor accepts online payment only');
    }
    const fee = doctor?.consultationFeePiasters;
    if (typeof fee !== 'number' || !Number.isInteger(fee) || fee <= 0) {
      throw new BackendError('failed-precondition', 'The doctor has no consultation fee set');
    }
    const slot = await tx.get(slotPath(booking.slotId as string));
    const existing = await tx.get(paymentPath(bookingId));
    if (!confirmInTx(tx, bookingId, booking, slot)) throw new BackendError('failed-precondition', 'The slot is no longer held');
    if (existing?.status !== 'paid') {
      tx.merge(paymentPath(bookingId), {
        bookingId, doctorId: booking.doctorId, branchId: booking.branchId,
        amountPiasters: fee, method: 'clinic', status: 'pending',
      });
    }
    audit(tx, auditId, now(), {
      actorId: actor.uid, actorRole: actor.role, action: 'booking_confirmed_pay_at_clinic', subjectId: bookingId,
    });
  });
}

/**
 * Op 6 (REL-2): every paymentPending booking whose hold started more than HOLD_MS ago becomes
 * expired and its slot is freed. Each booking is re-checked inside its own transaction, so a
 * payment confirmed a moment earlier is never undone. Returns how many holds were released.
 */
export async function releaseExpiredHolds({ store, now }: Deps, limit = 200): Promise<number> {
  const cutoff = new Date(now().getTime() - HOLD_MS);
  const due = await store.query('bookings', [
    { field: 'status', op: '==', value: 'paymentPending' },
    { field: 'heldAt', op: '<=', value: cutoff },
  ], limit);
  let released = 0;
  for (const { id } of due) {
    const auditId = store.newId('audit_logs');
    const done = await store.runTransaction(async (tx) => {
      const b = await tx.get(bookingPath(id));
      const heldAt = b === undefined ? undefined : asDate(b.heldAt);
      if (b === undefined || b.status !== 'paymentPending' || heldAt === undefined || heldAt.getTime() > cutoff.getTime()) return false;
      const slot = await tx.get(slotPath(b.slotId as string));
      tx.update(bookingPath(id), { status: 'expired' });
      if (slot?.status === 'held' && slot.bookingId === id) {
        tx.update(slotPath(b.slotId as string), { status: 'free', bookingId: DELETE });
      }
      audit(tx, auditId, now(), { actorId: SYSTEM.uid, actorRole: SYSTEM.role, action: 'hold_expired', subjectId: id });
      return true;
    });
    if (done) released++;
  }
  return released;
}
