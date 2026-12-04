/**
 * Espelho no cliente de `prizeDraws/{tournamentId}` e das `entries` do Sorteio de brindes.
 *
 * Contrato em `docs/superpowers/specs/2026-12-04-sorteio-de-brindes-design.md`. O portal
 * NUNCA escreve aqui: toda escrita passa pelas callables (`organizer-ops.service.ts`).
 *
 * Os horários chegam do Firestore como `Timestamp` e viram milissegundos na leitura — o
 * resto do portal (telão, relógio da revelação) trabalha com número. O parse é defensivo
 * porque o documento é escrito por outro deploy: campo ausente vira valor neutro, nunca
 * exceção no meio do telão.
 */

export type PrizeDrawStatus = 'draft' | 'open' | 'live' | 'closed';
export type PrizeEligibility = 'registered' | 'all';
export type PrizeRequirementType = 'follow' | 'post_tag' | 'comment' | 'custom';
export type PrizeStatus = 'draft' | 'published';
export type PrizeAwardStatus = 'pending' | 'delivered' | 'absent' | 'unmet';
export type PrizeLogKind = 'drawn' | 'delivered' | 'absent' | 'unmet' | 'started' | 'closed';

export interface PrizeDrawRules {
  readonly onePrizePerAthlete: boolean;
  readonly requirePresence: boolean;
}

export interface PrizeRequirement {
  readonly id: string;
  readonly type: PrizeRequirementType;
  /** "@perfil", sem URL. */
  readonly handle: string | null;
  /** Link do post, para `comment`. */
  readonly url: string | null;
  /** Obrigatório em `custom`; observação nos demais. */
  readonly text: string | null;
}

export interface PrizeAward {
  readonly index: number;
  readonly uid: string;
  readonly displayName: string;
  readonly photoUrl: string | null;
  readonly luckyNumber: number;
  /** Milissegundos — âncora da animação de revelação. */
  readonly drawnAt: number | null;
  readonly status: PrizeAwardStatus;
  readonly resolvedAt: number | null;
  readonly unmetRequirementId: string | null;
  readonly checkedRequirementIds: readonly string[];
}

export interface Prize {
  readonly id: string;
  readonly name: string;
  readonly quantity: number;
  readonly sponsorName: string | null;
  readonly imageUrl: string | null;
  readonly eligibility: PrizeEligibility;
  readonly requirements: readonly PrizeRequirement[];
  readonly status: PrizeStatus;
  readonly awards: readonly PrizeAward[];
}

export interface PrizeLogEntry {
  readonly index: number;
  readonly at: number | null;
  readonly hash: string;
  readonly kind: PrizeLogKind;
  readonly prizeId: string | null;
  readonly awardIndex: number | null;
  readonly uid: string | null;
  readonly eligibleCount: number | null;
}

export interface PrizeDraw {
  readonly tournamentId: string;
  readonly status: PrizeDrawStatus;
  readonly rules: PrizeDrawRules;
  readonly drawAt: number | null;
  readonly prizes: readonly Prize[];
  readonly entrantCounts: Readonly<Record<string, number>>;
  readonly nextLuckyNumber: number;
  readonly log: readonly PrizeLogEntry[];
  readonly genesisHash: string;
  readonly headHash: string;
}

export interface PrizeDrawWin {
  readonly prizeId: string;
  readonly awardIndex: number;
  readonly pickupCode: string;
}

export interface PrizeDrawEntry {
  readonly uid: string;
  readonly displayName: string;
  readonly photoUrl: string | null;
  readonly luckyNumber: number;
  readonly instagramHandle: string | null;
  readonly prizeIds: readonly string[];
  /** `{ [prizeId]: { [requirementId]: millis } }` */
  readonly declarations: Readonly<Record<string, Readonly<Record<string, number>>>>;
  readonly wins: readonly PrizeDrawWin[];
}

export const DEFAULT_PRIZE_DRAW_RULES: PrizeDrawRules = {
  onePrizePerAthlete: true,
  requirePresence: true,
};

// ── Parse ───────────────────────────────────────────────────────────────────

type Raw = Record<string, unknown>;

function obj(v: unknown): Raw {
  return v != null && typeof v === 'object' && !Array.isArray(v) ? (v as Raw) : {};
}

function arr(v: unknown): unknown[] {
  return Array.isArray(v) ? v : [];
}

function str(v: unknown): string {
  return typeof v === 'string' ? v : '';
}

function optStr(v: unknown): string | null {
  return typeof v === 'string' && v.trim() ? v.trim() : null;
}

function num(v: unknown, fallback = 0): number {
  return typeof v === 'number' && Number.isFinite(v) ? v : fallback;
}

function optNum(v: unknown): number | null {
  return typeof v === 'number' && Number.isFinite(v) ? v : null;
}

function oneOf<T extends string>(v: unknown, allowed: readonly T[], fallback: T): T {
  return allowed.includes(v as T) ? (v as T) : fallback;
}

/** `Timestamp` do Firestore, `{seconds}` serializado ou número em ms → ms. */
export function toMillis(v: unknown): number | null {
  if (typeof v === 'number' && Number.isFinite(v)) return v;
  if (v instanceof Date) return v.getTime();
  const o = obj(v);
  const toMillisFn = o['toMillis'];
  if (typeof toMillisFn === 'function') return (toMillisFn as () => number).call(v);
  const seconds = o['seconds'] ?? o['_seconds'];
  if (typeof seconds === 'number') {
    const nanos = num(o['nanoseconds'] ?? o['_nanoseconds']);
    return seconds * 1000 + Math.floor(nanos / 1e6);
  }
  return null;
}

const REQUIREMENT_TYPES: readonly PrizeRequirementType[] = ['follow', 'post_tag', 'comment', 'custom'];
const AWARD_STATUSES: readonly PrizeAwardStatus[] = ['pending', 'delivered', 'absent', 'unmet'];
const LOG_KINDS: readonly PrizeLogKind[] = ['drawn', 'delivered', 'absent', 'unmet', 'started', 'closed'];

function parseRequirement(raw: unknown): PrizeRequirement {
  const r = obj(raw);
  return {
    id: str(r['id']),
    type: oneOf(r['type'], REQUIREMENT_TYPES, 'custom'),
    handle: optStr(r['handle']),
    url: optStr(r['url']),
    text: optStr(r['text']),
  };
}

function parseAward(raw: unknown, position: number): PrizeAward {
  const a = obj(raw);
  return {
    index: num(a['index'], position),
    uid: str(a['uid']),
    displayName: str(a['displayName']) || 'Atleta',
    photoUrl: optStr(a['photoUrl']),
    luckyNumber: num(a['luckyNumber']),
    drawnAt: toMillis(a['drawnAt']),
    status: oneOf(a['status'], AWARD_STATUSES, 'pending'),
    resolvedAt: toMillis(a['resolvedAt']),
    unmetRequirementId: optStr(a['unmetRequirementId']),
    checkedRequirementIds: arr(a['checkedRequirementIds']).filter((x): x is string => typeof x === 'string'),
  };
}

function parsePrize(raw: unknown): Prize {
  const p = obj(raw);
  return {
    id: str(p['id']),
    name: str(p['name']),
    quantity: Math.max(1, Math.floor(num(p['quantity'], 1))),
    sponsorName: optStr(p['sponsorName']),
    imageUrl: optStr(p['imageUrl']),
    eligibility: oneOf(p['eligibility'], ['registered', 'all'] as const, 'registered'),
    requirements: arr(p['requirements']).map(parseRequirement),
    status: oneOf(p['status'], ['draft', 'published'] as const, 'draft'),
    awards: arr(p['awards']).map(parseAward),
  };
}

function parseLogEntry(raw: unknown, position: number): PrizeLogEntry {
  const l = obj(raw);
  return {
    index: num(l['index'], position),
    at: toMillis(l['at']),
    hash: str(l['hash']),
    kind: oneOf(l['kind'], LOG_KINDS, 'drawn'),
    prizeId: optStr(l['prizeId']),
    awardIndex: optNum(l['awardIndex']),
    uid: optStr(l['uid']),
    eligibleCount: optNum(l['eligibleCount']),
  };
}

function parseCounts(raw: unknown): Record<string, number> {
  return Object.fromEntries(
    Object.entries(obj(raw)).map(([k, v]) => [k, Math.max(0, num(v))] as const),
  );
}

export function parsePrizeDraw(tournamentId: string, raw: Raw): PrizeDraw {
  const rules = obj(raw['rules']);
  return {
    tournamentId: str(raw['tournamentId']) || tournamentId,
    status: oneOf(raw['status'], ['draft', 'open', 'live', 'closed'] as const, 'draft'),
    rules: {
      onePrizePerAthlete:
        typeof rules['onePrizePerAthlete'] === 'boolean'
          ? rules['onePrizePerAthlete']
          : DEFAULT_PRIZE_DRAW_RULES.onePrizePerAthlete,
      requirePresence:
        typeof rules['requirePresence'] === 'boolean'
          ? rules['requirePresence']
          : DEFAULT_PRIZE_DRAW_RULES.requirePresence,
    },
    drawAt: toMillis(raw['drawAt']),
    prizes: arr(raw['prizes']).map(parsePrize),
    entrantCounts: parseCounts(raw['entrantCounts']),
    nextLuckyNumber: num(raw['nextLuckyNumber'], 1),
    log: arr(raw['log']).map(parseLogEntry),
    genesisHash: str(raw['genesisHash']),
    headHash: str(raw['headHash']),
  };
}

function parseDeclarations(raw: unknown): Record<string, Record<string, number>> {
  return Object.fromEntries(
    Object.entries(obj(raw)).map(([prizeId, reqs]) => [
      prizeId,
      Object.fromEntries(
        Object.entries(obj(reqs)).map(([reqId, at]) => [reqId, toMillis(at) ?? 0] as const),
      ),
    ]),
  );
}

export function parsePrizeDrawEntry(uid: string, raw: Raw): PrizeDrawEntry {
  return {
    uid: str(raw['uid']) || uid,
    displayName: str(raw['displayName']) || 'Atleta',
    photoUrl: optStr(raw['photoUrl']),
    luckyNumber: num(raw['luckyNumber']),
    instagramHandle: optStr(raw['instagramHandle']),
    prizeIds: arr(raw['prizeIds']).filter((x): x is string => typeof x === 'string'),
    declarations: parseDeclarations(raw['declarations']),
    wins: arr(raw['wins']).map((w) => {
      const o = obj(w);
      return { prizeId: str(o['prizeId']), awardIndex: num(o['awardIndex']), pickupCode: str(o['pickupCode']) };
    }),
  };
}
