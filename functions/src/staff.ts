import { audit } from './audit.ts';
import type { Actor, Deps } from './store.ts';
import { BackendError } from './store.ts';

// Staff provisioning (docs/PHASE2_SERVER_OPERATIONS.md: 13). Clients can self-register only as
// patient or doctor (firestore.rules). A receptionist account is created here, by an
// administrator, with the branches the receptionist works at (FR-116). Administrator accounts
// are not created by this API: set them up by hand in the Firebase console (see docs).

export interface AuthAdmin {
  /** The Firebase Auth account must already exist (the person signed in once, or the admin created it). */
  getUserByEmail(email: string): Promise<{ uid: string } | undefined>;
  setCustomClaims(uid: string, claims: Record<string, unknown>): Promise<void>;
}

export async function provisionReceptionist(
  { store, now }: Deps, auth: AuthAdmin, actor: Actor, email: string, branchIds: string[],
): Promise<{ uid: string }> {
  if (actor.role !== 'administrator') throw new BackendError('permission-denied', 'Administrators only');
  if (typeof email !== 'string' || !email.includes('@')) throw new BackendError('invalid-argument', 'A valid email is required');
  if (!Array.isArray(branchIds) || branchIds.length === 0 || branchIds.length > 30
      || branchIds.some((b) => typeof b !== 'string' || b === '' || b.includes('/'))) {
    throw new BackendError('invalid-argument', 'Between 1 and 30 branch ids are required');
  }
  const branches = [...new Set(branchIds)];
  const user = await auth.getUserByEmail(email);
  if (user === undefined) throw new BackendError('not-found', 'No account with this email');
  const auditId = store.newId('audit_logs');
  await store.runTransaction(async (tx) => {
    for (const b of branches) {
      if ((await tx.get(`branches/${b}`)) === undefined) throw new BackendError('not-found', `Branch ${b} does not exist`);
    }
    const existing = await tx.get(`users/${user.uid}`);
    if (existing !== undefined && String(existing.role).toLowerCase() !== 'receptionist') {
      throw new BackendError('failed-precondition', 'This account already has another role; a role is never changed');
    }
    tx.merge(`users/${user.uid}`, { role: 'receptionist', email, branchIds: branches, provisionedBy: actor.uid, provisionedAt: now() });
    audit(tx, auditId, now(), {
      actorId: actor.uid, actorRole: actor.role, action: 'receptionist_provisioned', subjectId: user.uid,
      details: { branchIds: branches },
    });
  });
  await auth.setCustomClaims(user.uid, { role: 'receptionist', branchIds: branches });
  return { uid: user.uid };
}
