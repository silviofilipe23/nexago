import {FieldValue, Timestamp} from "firebase-admin/firestore";

/**
 * Firestore fake em memória para testes de unidade — implementa apenas o que
 * os módulos de rating/ranking usam: doc get/set (merge profundo), collection
 * add/doc, queries `where` (igualdade, array-contains e intervalos `<`, `<=`,
 * `>`, `>=`) + `orderBy` (empate pelo caminho, como o Firestore) + `startAfter`
 * (valor ou snapshot de doc) / `limit`, `collectionGroup`, `getAll` em
 * lote, `batch()` (aplicado no commit) e transações sequenciais.
 *
 * O sufixo `.test-helper.ts` fica fora do glob `lib/**​/*.test.js` do harness.
 */

export type DocData = Record<string, unknown>;

function isPlainObject(value: unknown): value is DocData {
  return (
    value != null &&
    typeof value === "object" &&
    !Array.isArray(value) &&
    Object.getPrototypeOf(value) === Object.prototype
  );
}

export function mergeDeep(target: DocData, source: DocData): DocData {
  const out: DocData = {...target};
  for (const [key, value] of Object.entries(source)) {
    if (isPlainObject(value) && isPlainObject(out[key])) {
      out[key] = mergeDeep(out[key] as DocData, value);
    } else {
      out[key] = value;
    }
  }
  return out;
}

/**
 * Valor final de um sentinela `increment`/`arrayUnion`/`arrayRemove`/`delete` aplicado sobre
 * `current`, como o Firestore faria. `undefined` quando o campo deve sumir; o próprio valor
 * quando não é um desses sentinelas (ex.: `serverTimestamp`, que segue cru).
 */
function applyTransform(current: unknown, value: unknown): unknown {
  if (!(value instanceof FieldValue)) return value;
  if (value.isEqual(FieldValue.delete())) return undefined;
  const raw = value as unknown as {operand?: unknown; elements?: unknown};
  if (typeof raw.operand === "number") {
    return (typeof current === "number" ? current : 0) + raw.operand;
  }
  if (Array.isArray(raw.elements)) {
    const base = Array.isArray(current) ? current : [];
    if (value.isEqual(FieldValue.arrayUnion(...raw.elements))) {
      return [...base, ...raw.elements.filter((e) => !base.includes(e))];
    }
    return base.filter((e) => !(raw.elements as unknown[]).includes(e));
  }
  return value;
}

/** `mergeDeep` que aplica os sentinelas de `FieldValue` em vez de gravá-los crus. */
function mergeDeepApplying(target: DocData, source: DocData): DocData {
  const out: DocData = {...target};
  for (const [key, value] of Object.entries(source)) {
    if (isPlainObject(value)) {
      out[key] = mergeDeepApplying(isPlainObject(out[key]) ? out[key] as DocData : {}, value);
      continue;
    }
    const next = applyTransform(out[key], value);
    if (next === undefined) delete out[key];
    else out[key] = next;
  }
  return out;
}

function orderValue(raw: unknown): number | string {
  if (raw instanceof Timestamp) return raw.toMillis();
  // O Admin SDK grava `Date` como Timestamp; aqui ele fica cru no store.
  if (raw instanceof Date) return raw.getTime();
  if (typeof raw === "number") return raw;
  return String(raw ?? "");
}

/** `where` do fake: igualdade, `array-contains` e intervalos. Intervalo só compara valores do
 *  mesmo tipo (Timestamp vira millis), como o Firestore — campo ausente ou de outro tipo não casa. */
/** Campo por caminho com ponto (`delivery.pickupDeadline`), como o `where` do Firestore. */
function fieldAt(doc: DocData | undefined, field: string): unknown {
  if (!field.includes(".")) return doc?.[field];
  return field.split(".").reduce<unknown>((v, k) => (isPlainObject(v) ? v[k] : undefined), doc);
}

function matchesWhere(actual: unknown, op: string, value: unknown): boolean {
  if (op === "array-contains") return Array.isArray(actual) && actual.includes(value);
  if (op === "array-contains-any") {
    return Array.isArray(actual) && Array.isArray(value) && value.some((v) => actual.includes(v));
  }
  if (op === "in") return Array.isArray(value) && value.includes(actual);
  if (op === "<" || op === "<=" || op === ">" || op === ">=") {
    if (actual == null) return false;
    const a = orderValue(actual);
    const b = orderValue(value);
    if (typeof a !== typeof b) return false;
    if (op === "<") return a < b;
    if (op === "<=") return a <= b;
    if (op === ">") return a > b;
    return a >= b;
  }
  return actual === value;
}

export interface FakeDocSnapshot {
  exists: boolean;
  id: string;
  data: () => DocData | undefined;
  ref: FakeDocRef;
}

export interface FakeDocRef {
  path: string;
  id: string;
  parent: {parent: FakeDocRef | null};
  get: () => Promise<FakeDocSnapshot>;
  set: (data: DocData, opts?: {merge?: boolean}) => Promise<void>;
  create: (data: DocData) => Promise<void>;
  update: (data: DocData) => Promise<void>;
  delete: () => Promise<void>;
  collection: (subPath: string) => ReturnType<FakeFirestore["collection"]>;
}

export interface FakeFirestoreOptions {
  /**
   * Aplica `increment`/`arrayUnion`/`arrayRemove`/`delete` como o Firestore. Desligado por
   * padrão: testes antigos comparam o sentinela cru gravado no store.
   */
  applyFieldTransforms?: boolean;
}

export class FakeFirestore {
  store = new Map<string, DocData>();
  private autoIdSeq = 0;
  private readonly applyFieldTransforms: boolean;

  constructor(options: FakeFirestoreOptions = {}) {
    this.applyFieldTransforms = options.applyFieldTransforms === true;
  }

  private nextAutoId(): string {
    this.autoIdSeq += 1;
    return `auto_${this.autoIdSeq}`;
  }

  seedDoc(path: string, data: DocData): void {
    this.store.set(path, data);
  }

  doc(path: string) {
    return this.makeRef(path);
  }

  private makeRef(path: string): FakeDocRef {
    const self = this;
    // Espelha `DocumentReference.parent.parent`: pula o nome da coleção-pai e
    // aponta pro documento avô (ex.: "a/b/c/d" -> parent.parent = doc "a/b").
    const segments = path.split("/");
    const grandparentPath = segments.length >= 4 ? segments.slice(0, -2).join("/") : null;
    return {
      path,
      id: segments[segments.length - 1] ?? "",
      parent: {
        parent: grandparentPath ? self.makeRef(grandparentPath) : null,
      },
      get: async () => self.snapshotOf(path),
      set: async (data: DocData, opts?: {merge?: boolean}) => {
        self.write(path, data, opts);
      },
      create: async (data: DocData) => {
        // Espelha o Admin SDK: `create` em doc existente falha com ALREADY_EXISTS (código 6).
        if (self.store.has(path)) {
          const error = new Error(`6 ALREADY_EXISTS: Document already exists: ${path}`);
          (error as Error & {code: number}).code = 6;
          throw error;
        }
        self.write(path, data);
      },
      update: async (data: DocData) => {
        if (!self.store.has(path)) throw new Error(`update em doc ausente: ${path}`);
        self.write(path, data, {merge: true});
      },
      delete: async () => {
        self.store.delete(path);
      },
      collection: (subPath: string) => self.collection(`${path}/${subPath}`),
    };
  }

  /** `getAll` do Admin SDK: lote de refs -> snapshots, na mesma ordem pedida. */
  async getAll(...refs: Array<{path: string}>) {
    return refs.map((ref) => this.snapshotOf(ref.path));
  }

  private snapshotOf(path: string) {
    const data = this.store.get(path);
    return {
      exists: data != null,
      id: path.split("/").pop() ?? "",
      data: () => (data ? {...data} : undefined),
      ref: this.makeRef(path),
    };
  }

  private write(path: string, data: DocData, opts?: {merge?: boolean}): void {
    const prev = this.store.get(path);
    if (this.applyFieldTransforms) {
      this.store.set(path, mergeDeepApplying(opts?.merge && prev ? prev : {}, data));
      return;
    }
    this.store.set(path, opts?.merge && prev ? mergeDeep(prev, data) : data);
  }

  collection(path: string) {
    const self = this;
    return {
      doc: (id?: string) => self.makeRef(`${path}/${id ?? self.nextAutoId()}`),
      add: async (data: DocData) => {
        const id = self.nextAutoId();
        self.write(`${path}/${id}`, data);
        return self.makeRef(`${path}/${id}`);
      },
      ...self.makeQuery((parentPath) => parentPath === path),
    };
  }

  /** `collectionGroup` do Admin SDK: toda coleção com esse id, em qualquer profundidade. */
  collectionGroup(collectionId: string) {
    return this.makeQuery((parentPath) => parentPath.split("/").pop() === collectionId);
  }

  private makeQuery(inScope: (parentPath: string) => boolean) {
    const self = this;
    interface QuerySpec {
      filters: Array<(doc: DocData) => boolean>;
      orderField?: string;
      startAfterValue?: unknown;
      limitCount?: number;
    }
    const build = (spec: QuerySpec) => ({
      where: (field: string, op: string, value: unknown) =>
        build({
          ...spec,
          filters: [...spec.filters, (doc: DocData) => matchesWhere(fieldAt(doc, field), op, value)],
        }),
      // `FieldPath.documentId()` vira "__name__" (ordena e corta pelo id do doc).
      orderBy: (field: unknown) => build({...spec, orderField: String(field)}),
      // Projeção do Admin SDK: no fake devolve o doc inteiro (quem testa campos lê só os que pediu).
      select: () => build(spec),
      startAfter: (value: unknown) => build({...spec, startAfterValue: value}),
      limit: (count: number) => build({...spec, limitCount: count}),
      get: async () => {
        let entries = [...self.store.entries()]
          .filter(([docPath]) => inScope(docPath.slice(0, docPath.lastIndexOf("/"))))
          .filter(([, data]) => spec.filters.every((fn) => fn(data)));
        if (spec.orderField) {
          const field = spec.orderField;
          const valueOf = (docPath: string, data: DocData | undefined) =>
            field === "__name__" ? docPath.slice(docPath.lastIndexOf("/") + 1) : fieldAt(data, field);
          // Como o Firestore: empate no campo ordena pelo caminho do doc.
          entries = entries.sort(([ap, a], [bp, b]) => {
            const av = orderValue(valueOf(ap, a));
            const bv = orderValue(valueOf(bp, b));
            if (av !== bv) return av < bv ? -1 : 1;
            return ap < bp ? -1 : ap > bp ? 1 : 0;
          });
          if (spec.startAfterValue != null) {
            const cursor = spec.startAfterValue as {ref?: {path?: unknown}; data?: unknown};
            if (typeof cursor.ref?.path === "string" && typeof cursor.data === "function") {
              // Cursor de snapshot (`startAfter(doc)`): valor do campo + caminho
              // desempatam, então página nenhuma pula docs de mesmo valor.
              const cutPath = cursor.ref.path;
              const cutValue = orderValue(valueOf(cutPath, (cursor.data as () => DocData | undefined)()));
              entries = entries.filter(([docPath, data]) => {
                const v = orderValue(valueOf(docPath, data));
                return v > cutValue || (v === cutValue && docPath > cutPath);
              });
            } else {
              const cutoff = orderValue(spec.startAfterValue);
              entries = entries.filter(([docPath, data]) => orderValue(valueOf(docPath, data)) > cutoff);
            }
          }
        }
        if (spec.limitCount != null) entries = entries.slice(0, spec.limitCount);
        return {
          docs: entries.map(([docPath]) => self.snapshotOf(docPath)),
          empty: entries.length === 0,
          size: entries.length,
        };
      },
    });
    return build({filters: []});
  }

  batch() {
    const self = this;
    const ops: Array<() => void> = [];
    return {
      set: (ref: {path: string}, data: DocData, opts?: {merge?: boolean}) => {
        ops.push(() => self.write(ref.path, data, opts));
      },
      update: (ref: {path: string}, data: DocData) => {
        ops.push(() => self.write(ref.path, data, {merge: true}));
      },
      delete: (ref: {path: string}) => {
        ops.push(() => self.store.delete(ref.path));
      },
      commit: async () => {
        for (const op of ops) op();
      },
    };
  }

  async runTransaction<T>(fn: (tx: unknown) => Promise<T>): Promise<T> {
    const self = this;
    // `Transaction.get` do Admin SDK aceita DocumentReference OU Query. O que
    // separa os dois aqui é o `path`: só a ref de documento tem.
    const isDocRef = (target: unknown): target is {path: string} =>
      typeof (target as {path?: unknown})?.path === "string";
    const tx = {
      get: async (target: unknown) => {
        if (isDocRef(target)) return self.snapshotOf(target.path);
        return (target as {get: () => Promise<unknown>}).get();
      },
      set: (ref: {path: string}, data: DocData, opts?: {merge?: boolean}) => {
        self.write(ref.path, data, opts);
      },
      create: (ref: {path: string}, data: DocData) => {
        // Como no Admin SDK: create em doc existente é erro.
        if (self.store.has(ref.path)) throw new Error(`create em doc existente: ${ref.path}`);
        self.write(ref.path, data);
      },
      update: (ref: {path: string}, data: DocData) => {
        // Espelha `ref.update` desta mesma classe e o Admin SDK de verdade:
        // update em doc ausente é ERRO, não upsert. Um fake permissivo aqui
        // deixaria passar teste verde sobre código que o Firestore real
        // recusaria — exatamente o que um dublê de transação existe pra pegar.
        if (!self.store.has(ref.path)) {
          throw new Error(`update em doc ausente: ${ref.path}`);
        }
        self.write(ref.path, data, {merge: true});
      },
      delete: (ref: {path: string}) => {
        self.store.delete(ref.path);
      },
    };
    return fn(tx);
  }
}
