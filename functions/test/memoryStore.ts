import type { Doc, Filter, Store, Tx } from '../src/store.ts';
import { DELETE } from '../src/store.ts';

const cmp = (a: unknown, b: unknown): number => {
  const x = a instanceof Date ? a.getTime() : (a as number);
  const y = b instanceof Date ? b.getTime() : (b as number);
  return x < y ? -1 : x > y ? 1 : 0;
};

/** structuredClone cannot copy the DELETE symbol, so clone fields one by one. */
const copy = (data: Doc): Doc => Object.fromEntries(
  Object.entries(data).map(([k, v]) => [k, typeof v === 'symbol' ? v : structuredClone(v)]),
);

const applyFields = (target: Doc, data: Doc): void => {
  for (const [k, v] of Object.entries(data)) {
    if (v === DELETE) delete target[k];
    else target[k] = v;
  }
};

/** In-memory Store for tests. Transactions buffer their writes and apply them at the end. */
export class MemoryStore implements Store {
  docs = new Map<string, Doc>();
  private counter = 0;
  /** Set to make the next commit fail, to test rollback. */
  failNextCommit = false;

  seed(path: string, data: Doc): void {
    this.docs.set(path, structuredClone(data));
  }
  read(path: string): Doc | undefined {
    const d = this.docs.get(path);
    return d === undefined ? undefined : structuredClone(d);
  }
  async get(path: string): Promise<Doc | undefined> {
    return this.read(path);
  }
  newId(collection: string): string {
    return `${collection.replace(/\W/g, '')}-${++this.counter}`;
  }
  async query(collection: string, filters: Filter[], limit = 1000) {
    const out: Array<{ id: string; data: Doc }> = [];
    for (const [path, data] of this.docs) {
      if (!path.startsWith(`${collection}/`) || path.slice(collection.length + 1).includes('/')) continue;
      const ok = filters.every((f) => {
        const c = cmp(data[f.field], f.value);
        return f.op === '==' ? data[f.field] !== undefined && c === 0
          : f.op === '<' ? c < 0 : f.op === '<=' ? c <= 0 : f.op === '>' ? c > 0 : c >= 0;
      });
      if (ok) out.push({ id: path.slice(collection.length + 1), data: structuredClone(data) });
      if (out.length >= limit) break;
    }
    return out;
  }
  async runTransaction<T>(fn: (tx: Tx) => Promise<T>): Promise<T> {
    const writes: Array<() => void> = [];
    const tx: Tx = {
      get: (p) => this.get(p),
      set: (p, data) => writes.push(() => void this.docs.set(p, copy(data))),
      merge: (p, data) => writes.push(() => {
        const cur = this.docs.get(p) ?? {};
        applyFields(cur, copy(data));
        this.docs.set(p, cur);
      }),
      update: (p, data) => writes.push(() => {
        const cur = this.docs.get(p);
        if (cur === undefined) throw new Error(`update of missing document ${p}`);
        applyFields(cur, copy(data));
      }),
      delete: (p) => writes.push(() => void this.docs.delete(p)),
    };
    const result = await fn(tx);
    if (this.failNextCommit) {
      this.failNextCommit = false;
      throw new Error('commit failed');
    }
    // all-or-nothing: apply on a snapshot, swap only if every write succeeded
    const snapshot = new Map([...this.docs].map(([k, v]) => [k, structuredClone(v)]));
    try {
      for (const w of writes) w();
    } catch (e) {
      this.docs = snapshot;
      throw e;
    }
    return result;
  }
}
