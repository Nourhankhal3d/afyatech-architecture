// Minimal storage port. The business rules in src/ depend on this interface only, so they run
// against an in-memory store in tests and against Firestore (src/firestoreStore.ts) in production.
// Time is never taken from a client: callers pass a trusted clock.

export type Doc = Record<string, unknown>;

/** Put this as a field value in update/merge to remove the field (FieldValue.delete()). */
export const DELETE: unique symbol = Symbol('delete');

export interface Filter {
  field: string;
  op: '==' | '<' | '<=' | '>' | '>=';
  value: unknown;
}

export interface Tx {
  get(path: string): Promise<Doc | undefined>;
  /** Replace the document. */
  set(path: string, data: Doc): void;
  /** Create or merge fields. */
  merge(path: string, data: Doc): void;
  /** Merge fields into an existing document; the commit fails if it does not exist. */
  update(path: string, data: Doc): void;
  delete(path: string): void;
}

export interface Store {
  get(path: string): Promise<Doc | undefined>;
  query(collection: string, filters: Filter[], limit?: number): Promise<Array<{ id: string; data: Doc }>>;
  newId(collection: string): string;
  /** Reads happen before writes; writes are applied atomically at the end. */
  runTransaction<T>(fn: (tx: Tx) => Promise<T>): Promise<T>;
}

export interface Deps {
  store: Store;
  now: () => Date;
}

export interface Actor {
  uid: string;
  role: string; // lowercase: patient | doctor | receptionist | administrator
  branchIds: string[];
}

export class BackendError extends Error {
  code: 'invalid-argument' | 'permission-denied' | 'not-found' | 'failed-precondition' | 'already-exists' | 'unavailable';
  constructor(code: BackendError['code'], message: string) {
    super(message);
    this.code = code;
  }
}

export const num = (v: unknown): number => (typeof v === 'number' ? v : Number.NaN);
export const asDate = (v: unknown): Date | undefined => (v instanceof Date ? v : undefined);

/** Firestore rejects undefined values, so drop them. */
export function clean(o: Record<string, unknown>): Doc {
  return Object.fromEntries(Object.entries(o).filter(([, v]) => v !== undefined));
}
