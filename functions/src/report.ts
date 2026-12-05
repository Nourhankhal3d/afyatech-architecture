import type { Actor, Deps, Filter } from './store.ts';
import { BackendError } from './store.ts';

// Daily report (FR-112 to FR-116), computed by the server so that scope (a doctor's own data, a
// receptionist's branches) is enforced in one place and the clients need no list access.

export interface DailyReport {
  bookings: number;
  attendance: number;
  payments: number;
}

export async function dailyReport(
  { store }: Deps, actor: Actor,
  req: { day: string; branchIds: string[]; utcOffsetMinutes?: number },
): Promise<DailyReport> {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(req.day);
  if (m === null || !Array.isArray(req.branchIds) || req.branchIds.length === 0 || req.branchIds.length > 30) {
    throw new BackendError('invalid-argument', 'A day (YYYY-MM-DD) and 1 to 30 branch ids are required');
  }
  if (actor.role === 'receptionist') {
    if (req.branchIds.some((b) => !actor.branchIds.includes(b))) throw new BackendError('permission-denied', 'Branch outside your scope');
  } else if (actor.role !== 'doctor' && actor.role !== 'administrator') {
    throw new BackendError('permission-denied', 'Not allowed');
  }
  const offset = req.utcOffsetMinutes ?? 120; // Cairo; the documents do not fix a time zone
  const start = new Date(Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3])) - offset * 60_000);
  const end = new Date(start.getTime() + 86_400_000);
  const range = (field: string): Filter[] => [{ field, op: '>=', value: start }, { field, op: '<', value: end }];
  const doctorOnly: Filter[] = actor.role === 'doctor' ? [{ field: 'doctorId', op: '==', value: actor.uid }] : [];

  const out: DailyReport = { bookings: 0, attendance: 0, payments: 0 };
  for (const branchId of new Set(req.branchIds)) {
    const branch: Filter = { field: 'branchId', op: '==', value: branchId };
    out.bookings += (await store.query('bookings', [branch, ...doctorOnly, ...range('slotStart')])).length;
    out.payments += (await store.query('payments', [branch, ...doctorOnly, { field: 'status', op: '==', value: 'paid' }, ...range('paidAt')])).length;
    const queue: Filter[] = actor.role === 'doctor'
      ? [{ field: 'queueId', op: '==', value: `${actor.uid}_${branchId}` }]
      : [branch];
    out.attendance += (await store.query('queue_entries', [...queue, { field: 'status', op: '==', value: 'done' }, ...range('checkedInAt')])).length;
  }
  return out;
}
