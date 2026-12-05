import type { Doc, Tx } from './store.ts';
import { clean } from './store.ts';

// Trusted audit log (SEC-US5, FR-111). Only server code writes events other than a client's own
// 'open_medical_file' record; the Security Rules allow no other client write to audit_logs.

export interface AuditEvent {
  actorId: string; // a uid, or 'system' for scheduled jobs and triggers
  actorRole: string;
  action: string;
  subjectId?: string;
  details?: Doc;
}

/** Adds the audit write to a transaction, so it commits or fails together with the change. */
export function audit(tx: Tx, id: string, at: Date, e: AuditEvent): void {
  tx.set(`audit_logs/${id}`, clean({ ...e, at }));
}

export const SYSTEM = { uid: 'system', role: 'system', branchIds: [] as string[] };
