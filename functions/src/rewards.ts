import { bookingPath } from './booking.ts';
import type { Deps } from './store.ts';
import { num } from './store.ts';

// Health rewards points and the booking-confirmed notification (Phase 3 document, Flow 3 and
// Flow 8: "+50 on the confirmation screen", points are stored in the patient profile and the
// Booking Service credits them after a confirmed booking).

export const BOOKING_POINTS = 50;

/**
 * Runs from a trigger when a booking becomes confirmed. Safe to repeat: the booking records
 * `pointsAwardedAt`, and the notification has a fixed id.
 */
export async function awardBookingPoints({ store, now }: Deps, bookingId: string): Promise<'awarded' | 'skipped'> {
  return store.runTransaction(async (tx) => {
    const booking = await tx.get(bookingPath(bookingId));
    if (booking === undefined || booking.status !== 'confirmed' || booking.pointsAwardedAt !== undefined) return 'skipped';
    const patientId = booking.patientId;
    if (typeof patientId !== 'string') return 'skipped';
    const user = await tx.get(`users/${patientId}`);
    if (user === undefined) return 'skipped';
    const current = Number.isFinite(num(user.rewardPoints)) ? num(user.rewardPoints) : 0;
    tx.merge(`users/${patientId}`, { rewardPoints: current + BOOKING_POINTS });
    tx.merge(bookingPath(bookingId), { pointsAwardedAt: now() });
    tx.set(`notifications/${bookingId}_confirmed`, {
      userId: patientId,
      type: 'appointment_confirmed',
      bookingId,
      doctorId: booking.doctorId,
      slotStart: booking.slotStart,
      read: false,
      createdAt: now(),
    });
    return 'awarded';
  });
}
