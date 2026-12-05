import type { Firestore, Query } from 'firebase-admin/firestore';
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import type { Doc, Filter, Store, Tx } from './store.ts';
import { DELETE } from './store.ts';

/** Firestore Timestamps become Dates, so the business rules never see Firestore types. */
export function fromFirestore(v: unknown): unknown {
  if (v instanceof Timestamp) return v.toDate();
  if (Array.isArray(v)) return v.map(fromFirestore);
  if (v !== null && typeof v === 'object' && Object.getPrototypeOf(v) === Object.prototype) {
    return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, fromFirestore(x)]));
  }
  return v;
}

const toFirestore = (data: Doc): Doc =>
  Object.fromEntries(Object.entries(data).map(([k, v]) => [k, v === DELETE ? FieldValue.delete() : v]));

export class FirestoreStore implements Store {
  db: Firestore;
  constructor(db: Firestore) {
    this.db = db;
  }

  async get(path: string): Promise<Doc | undefined> {
    const s = await this.db.doc(path).get();
    return s.exists ? (fromFirestore(s.data()) as Doc) : undefined;
  }

  newId(collection: string): string {
    return this.db.collection(collection).doc().id;
  }

  async query(collection: string, filters: Filter[], limit = 500) {
    let q: Query = this.db.collection(collection);
    for (const f of filters) q = q.where(f.field, f.op, f.value);
    const snap = await q.limit(limit).get();
    return snap.docs.map((d) => ({ id: d.id, data: fromFirestore(d.data()) as Doc }));
  }

  runTransaction<T>(fn: (tx: Tx) => Promise<T>): Promise<T> {
    return this.db.runTransaction(async (t) => {
      const tx: Tx = {
        get: async (path) => {
          const s = await t.get(this.db.doc(path));
          return s.exists ? (fromFirestore(s.data()) as Doc) : undefined;
        },
        set: (path, data) => void t.set(this.db.doc(path), toFirestore(data)),
        merge: (path, data) => void t.set(this.db.doc(path), toFirestore(data), { merge: true }),
        update: (path, data) => void t.update(this.db.doc(path), toFirestore(data)),
        delete: (path) => void t.delete(this.db.doc(path)),
      };
      return fn(tx);
    });
  }
}
