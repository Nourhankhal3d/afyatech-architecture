import { audit, SYSTEM } from './audit.ts';
import { assertBranch } from './booking.ts';
import type { Actor, Deps } from './store.ts';
import { asDate, BackendError } from './store.ts';

// Queue operations (docs/PHASE2_SERVER_OPERATIONS.md: 9).

/** FR-091 default; the documents leave the final value to the clinic ("to be confirmed"). */
export const NO_SHOW_MS = 15 * 60_000;

/**
 * FR-091: a patient who was called and did not arrive within the allowed time becomes no-show.
 * Each entry is re-read inside its transaction, so a patient who just entered is never marked.
 */
export async function markNoShows({ store, now }: Deps, limit = 200): Promise<number> {
  const cutoff = new Date(now().getTime() - NO_SHOW_MS);
  const due = await store.query('queue_entries', [
    { field: 'status', op: '==', value: 'called' },
    { field: 'calledAt', op: '<=', value: cutoff },
  ], limit);
  let marked = 0;
  for (const { id } of due) {
    const auditId = store.newId('audit_logs');
    const done = await store.runTransaction(async (tx) => {
      const e = await tx.get(`queue_entries/${id}`);
      const calledAt = e === undefined ? undefined : asDate(e.calledAt);
      if (e === undefined || e.status !== 'called' || calledAt === undefined || calledAt.getTime() > cutoff.getTime()) return false;
      tx.update(`queue_entries/${id}`, { status: 'noShow' });
      audit(tx, auditId, now(), { actorId: SYSTEM.uid, actorRole: SYSTEM.role, action: 'no_show_marked', subjectId: id });
      return true;
    });
    if (done) marked++;
  }
  return marked;
}

/**
 * FR-086 to FR-088: a late patient who confirms and is verified present at the clinic (FR-087)
 * gets a new turn at the end of the regular queue. The receptionist of the branch confirms the
 * presence; the check-in time is the server's.
 */
export async function rejoinLatePatient(
  { store, now }: Deps, actor: Actor, entryId: string, presentAtClinic: boolean,
): Promise<void> {
  const auditId = store.newId('audit_logs');
  await store.runTransaction(async (tx) => {
    const e = await tx.get(`queue_entries/${entryId}`);
    if (e === undefined) throw new BackendError('not-found', 'Queue entry not found');
    assertBranch(actor, e.branchId as string);
    if (e.status !== 'late') throw new BackendError('failed-precondition', 'Only a late patient can rejoin');
    if (!presentAtClinic) throw new BackendError('failed-precondition', 'The patient must be present at the clinic');
    tx.update(`queue_entries/${entryId}`, { status: 'waiting', queueType: 'regular', checkedInAt: now(), calledAt: null });
    audit(tx, auditId, now(), { actorId: actor.uid, actorRole: actor.role, action: 'late_patient_rejoined', subjectId: entryId });
  });
}
