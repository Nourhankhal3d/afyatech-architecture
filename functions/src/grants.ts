import { audit, SYSTEM } from './audit.ts';
import type { Deps, Doc } from './store.ts';

// Medical file grant revocation and trusted audit of admin decisions (operations 10 and 11).

/**
 * FR-099, SEC-1: when a visit becomes completed, the doctor's access to the patient's file ends.
 * Runs from a trigger on visits/{id}; it acts only on the open -> completed change.
 */
export async function revokeGrantOnVisitCompleted(
  { store, now }: Deps, visitId: string, before: Doc, after: Doc,
): Promise<boolean> {
  if (before.status === 'completed' || after.status !== 'completed') return false;
  const { doctorId, patientId } = after;
  if (typeof doctorId !== 'string' || typeof patientId !== 'string') return false;
  const auditId = store.newId('audit_logs');
  const grant = `medical_file_access/${doctorId}_${patientId}`;
  return store.runTransaction(async (tx) => {
    if ((await tx.get(grant)) === undefined) return false;
    tx.delete(grant);
    audit(tx, auditId, now(), {
      actorId: SYSTEM.uid, actorRole: SYSTEM.role, action: 'medical_file_grant_revoked', subjectId: patientId,
      details: { doctorId, visitId },
    });
    return true;
  });
}

/**
 * FR-111, SEC-US5: an administrator approves or rejects a doctor from the client (the rules allow
 * only that), so the decision is audited here, from a trigger, where the client cannot skip it.
 * The trigger does not know the acting administrator; Firestore events carry no auth context.
 */
export async function auditVerificationChange(
  { store, now }: Deps, doctorId: string, before: Doc, after: Doc,
): Promise<boolean> {
  if (before.verificationStatus === after.verificationStatus) return false;
  const auditId = store.newId('audit_logs');
  await store.runTransaction(async (tx) => {
    audit(tx, auditId, now(), {
      actorId: SYSTEM.uid, actorRole: SYSTEM.role, action: 'doctor_verification_changed', subjectId: doctorId,
      details: { from: String(before.verificationStatus), to: String(after.verificationStatus) },
    });
  });
  return true;
}
