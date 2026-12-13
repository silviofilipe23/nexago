/**
 * Sorteio nexaGO para atletas — o que o portal lê do doc público e das callables.
 *
 * Contrato: `docs/superpowers/specs/2026-12-08-sorteio-nexago-atletas-design.md` (o mesmo que o
 * backend, o backoffice e o app seguem). Datas chegam como `Timestamp` do Firestore ou em ms (as
 * callables devolvem ms); aqui tudo vira ms para a tela não depender do SDK.
 *
 * Arquivo puro: nada de Firebase, para entrar em qualquer chunk e ser testado sem emulador.
 */

/**
 * `signup`: o atleta se inscreve (`joinRaffle`). `everyone`: vale para todos os atletas ativos com o
 * app instalado, sem inscrição. `selected`: a equipe escolhe no backoffice quem participa (cada
 * escolhido ganha a sua entrada, com número da sorte); ninguém se inscreve. Sorteio sem o campo (ou
 * com valor desconhecido) é `signup`.
 */
export const ENTRY_MODES = ['signup', 'everyone', 'selected'] as const;
export type EntryMode = (typeof ENTRY_MODES)[number];

/** Item extra que `getRaffleEligibility` devolve em `everyone` (não é um requisito configurado). */
export const APP_INSTALLED_CHECK_ID = 'app_installed';

export const RAFFLE_STATUSES = ['draft', 'open', 'closed', 'drawn', 'cancelled'] as const;
export type RaffleStatus = (typeof RAFFLE_STATUSES)[number];

export const AUTO_REQUIREMENT_KINDS = [
  'profile_complete',
  'phone_verified',
  'sport',
  'location',
  'min_tournaments',
  'min_bookings',
  'account_before',
  'gender',
] as const;
export const DECLARED_REQUIREMENT_KINDS = ['follow', 'post_tag', 'comment', 'custom'] as const;
export type AutoRequirementKind = (typeof AUTO_REQUIREMENT_KINDS)[number];
export type DeclaredRequirementKind = (typeof DECLARED_REQUIREMENT_KINDS)[number];
export type RequirementKind = AutoRequirementKind | DeclaredRequirementKind;

/** Declarados que dependem do Instagram do atleta para a equipe conferir. */
export const INSTAGRAM_REQUIREMENT_KINDS: readonly RequirementKind[] = ['follow', 'post_tag', 'comment'];

export interface RafflePrize {
  id: string;
  name: string;
  quantity: number;
  sponsorName: string | null;
  imageUrl: string | null;
}

export interface RaffleRequirement {
  id: string;
  kind: RequirementKind;
  sports: string[];
  state: string | null;
  city: string | null;
  min: number | null;
  beforeMs: number | null;
  handle: string | null;
  url: string | null;
  text: string | null;
  /** Só no `gender`: "M" ou "F". */
  gender: 'M' | 'F' | null;
}

export interface RaffleReferral {
  enabled: boolean;
  ticketsPerReferral: number;
  maxBonusTickets: number;
}

export type WinnerStatus = 'pending' | 'delivered' | 'disqualified';

export interface RaffleWinner {
  slot: number;
  prizeId: string;
  uid: string;
  publicName: string;
  photoUrl: string | null;
  /** `null` em `everyone` (sem inscrição, sem número da sorte). */
  luckyNumber: number | null;
  tickets: number;
  status: WinnerStatus;
  fromAlternate: boolean;
}

export interface RaffleAlternate {
  uid: string;
  publicName: string;
  photoUrl: string | null;
  /** `null` em `everyone`. */
  luckyNumber: number | null;
  tickets: number;
  promoted: boolean;
}

export type RaffleLogKind =
  | 'published'
  | 'closed'
  | 'drawn'
  | 'skipped'
  | 'delivered'
  | 'disqualified'
  | 'promoted'
  | 'cancelled';

export interface RaffleLogEntry {
  index: number;
  atMs: number | null;
  kind: RaffleLogKind;
  uid: string | null;
  prizeId: string | null;
  detail: string | null;
  hash: string;
}

export interface RaffleDrawProof {
  entriesDigest: string;
  entrantCount: number;
  ticketCount: number;
}

export interface Raffle {
  id: string;
  title: string;
  description: string;
  coverUrl: string | null;
  status: RaffleStatus;
  entryMode: EntryMode;
  closesAtMs: number;
  drawAtMs: number | null;
  prizes: RafflePrize[];
  requirements: RaffleRequirement[];
  referral: RaffleReferral;
  /** Sempre 0 em `everyone`: o total de concorrentes sai em `drawProof.entrantCount`. */
  entrantCount: number;
  ticketCount: number;
  winners: RaffleWinner[];
  alternatesList: RaffleAlternate[];
  drawProof: RaffleDrawProof | null;
  log: RaffleLogEntry[];
  genesisHash: string;
  headHash: string;
  drawnAtMs: number | null;
  cancelReason: string | null;
}

/** A entrada do próprio atleta (`entries/{uid}`), como as callables devolvem. */
export interface RaffleEntry {
  uid: string;
  publicName: string;
  luckyNumber: number;
  tickets: number;
  refCode: string;
  referralCount: number;
  instagramHandle: string | null;
}

export interface RequirementCheck {
  requirementId: string;
  /** `null` = requisito declarado: quem responde é o atleta. */
  met: boolean | null;
  /** Ex.: "1 de 2 torneios". */
  progress: string | null;
}

export interface RaffleEligibility {
  entryMode: EntryMode;
  /** Em `everyone`, inclui o item `app_installed`. */
  checks: RequirementCheck[];
  /** Só os automáticos. */
  eligible: boolean;
  /** `signup`/`selected`: tem entrada. `everyone`: cumpre tudo e tem o cadastro concluído. */
  participating: boolean;
  /** Sempre `null` em `everyone`. */
  entry: RaffleEntry | null;
}

export interface JoinRaffleResult {
  entry: RaffleEntry;
  alreadyJoined: boolean;
}

type Raw = Record<string, unknown>;

const LOG_KINDS: readonly RaffleLogKind[] = [
  'published',
  'closed',
  'drawn',
  'skipped',
  'delivered',
  'disqualified',
  'promoted',
  'cancelled',
];
const REQUIREMENT_KINDS: readonly string[] = [...AUTO_REQUIREMENT_KINDS, ...DECLARED_REQUIREMENT_KINDS];

function isObj(value: unknown): value is Raw {
  return value != null && typeof value === 'object' && !Array.isArray(value);
}

function text(value: unknown): string {
  return typeof value === 'string' ? value.trim() : '';
}

function textOrNull(value: unknown): string | null {
  return text(value) || null;
}

function num(value: unknown, fallback = 0): number {
  return typeof value === 'number' && Number.isFinite(value) ? value : fallback;
}

function numOrNull(value: unknown): number | null {
  return typeof value === 'number' && Number.isFinite(value) ? value : null;
}

function list(value: unknown): unknown[] {
  return Array.isArray(value) ? value : [];
}

export function entryModeOf(value: unknown): EntryMode {
  return (ENTRY_MODES as readonly unknown[]).includes(value) ? (value as EntryMode) : 'signup';
}

/** `Timestamp` do SDK (`toMillis`), `{seconds}` serializado ou ms → ms. */
export function millisOf(value: unknown): number | null {
  if (typeof value === 'number' && Number.isFinite(value)) return value;
  if (!isObj(value)) return null;
  const toMillis = value['toMillis'];
  if (typeof toMillis === 'function') {
    const ms = (toMillis as () => unknown).call(value);
    return typeof ms === 'number' && Number.isFinite(ms) ? ms : null;
  }
  const seconds = value['seconds'] ?? value['_seconds'];
  return typeof seconds === 'number' ? seconds * 1000 : null;
}

function prizeFrom(raw: unknown): RafflePrize | null {
  if (!isObj(raw)) return null;
  const id = text(raw['id']);
  const name = text(raw['name']);
  if (!id || !name) return null;
  return {
    id,
    name,
    quantity: Math.max(1, num(raw['quantity'], 1)),
    sponsorName: textOrNull(raw['sponsorName']),
    imageUrl: textOrNull(raw['imageUrl']),
  };
}

function requirementFrom(raw: unknown): RaffleRequirement | null {
  if (!isObj(raw)) return null;
  const id = text(raw['id']);
  const kind = text(raw['kind']);
  if (!id || !REQUIREMENT_KINDS.includes(kind)) return null;
  return {
    id,
    kind: kind as RequirementKind,
    sports: list(raw['sports']).map(text).filter(Boolean),
    state: textOrNull(raw['state'])?.toUpperCase() ?? null,
    city: textOrNull(raw['city']),
    min: numOrNull(raw['min']),
    beforeMs: millisOf(raw['before']) ?? numOrNull(raw['beforeMs']),
    handle: textOrNull(raw['handle']),
    url: textOrNull(raw['url']),
    text: textOrNull(raw['text']),
    gender: raw['gender'] === 'M' || raw['gender'] === 'F' ? raw['gender'] : null,
  };
}

function referralFrom(raw: unknown): RaffleReferral {
  const r = isObj(raw) ? raw : {};
  return {
    enabled: r['enabled'] === true,
    ticketsPerReferral: Math.max(1, num(r['ticketsPerReferral'], 1)),
    maxBonusTickets: Math.max(0, num(r['maxBonusTickets'], 0)),
  };
}

function winnerFrom(raw: unknown): RaffleWinner | null {
  if (!isObj(raw)) return null;
  const uid = text(raw['uid']);
  const prizeId = text(raw['prizeId']);
  if (!uid || !prizeId) return null;
  const status = text(raw['status']);
  return {
    slot: num(raw['slot']),
    prizeId,
    uid,
    publicName: text(raw['publicName']) || 'Atleta',
    photoUrl: textOrNull(raw['photoUrl']),
    luckyNumber: numOrNull(raw['luckyNumber']),
    tickets: Math.max(1, num(raw['tickets'], 1)),
    status: status === 'delivered' || status === 'disqualified' ? status : 'pending',
    fromAlternate: raw['fromAlternate'] === true,
  };
}

function alternateFrom(raw: unknown): RaffleAlternate | null {
  if (!isObj(raw)) return null;
  const uid = text(raw['uid']);
  if (!uid) return null;
  return {
    uid,
    publicName: text(raw['publicName']) || 'Atleta',
    photoUrl: textOrNull(raw['photoUrl']),
    luckyNumber: numOrNull(raw['luckyNumber']),
    tickets: Math.max(1, num(raw['tickets'], 1)),
    promoted: raw['promoted'] === true,
  };
}

function logFrom(raw: unknown): RaffleLogEntry | null {
  if (!isObj(raw)) return null;
  const kind = text(raw['kind']) as RaffleLogKind;
  const hash = text(raw['hash']);
  if (!LOG_KINDS.includes(kind) || !hash) return null;
  return {
    index: num(raw['index']),
    atMs: millisOf(raw['at']),
    kind,
    uid: textOrNull(raw['uid']),
    prizeId: textOrNull(raw['prizeId']),
    detail: textOrNull(raw['detail']),
    hash,
  };
}

function drawProofFrom(raw: unknown): RaffleDrawProof | null {
  if (!isObj(raw)) return null;
  const entriesDigest = text(raw['entriesDigest']);
  if (!entriesDigest) return null;
  return {
    entriesDigest,
    entrantCount: num(raw['entrantCount']),
    ticketCount: num(raw['ticketCount']),
  };
}

function compact<T>(items: (T | null)[]): T[] {
  return items.filter((item): item is T => item !== null);
}

/** Doc público → `Raffle`. Sem título, status conhecido ou prazo, devolve `null` (link quebrado). */
export function raffleFromDoc(id: string, data: unknown): Raffle | null {
  if (!isObj(data)) return null;
  const status = text(data['status']) as RaffleStatus;
  const title = text(data['title']);
  const closesAtMs = millisOf(data['closesAt']);
  if (!RAFFLE_STATUSES.includes(status) || !title || closesAtMs === null) return null;
  return {
    id,
    title,
    description: text(data['description']),
    coverUrl: textOrNull(data['coverUrl']),
    status,
    entryMode: entryModeOf(data['entryMode']),
    closesAtMs,
    drawAtMs: millisOf(data['drawAt']),
    prizes: compact(list(data['prizes']).map(prizeFrom)),
    requirements: compact(list(data['requirements']).map(requirementFrom)),
    referral: referralFrom(data['referral']),
    entrantCount: Math.max(0, num(data['entrantCount'])),
    ticketCount: Math.max(0, num(data['ticketCount'])),
    winners: compact(list(data['winners']).map(winnerFrom)).sort((a, b) => a.slot - b.slot),
    alternatesList: compact(list(data['alternatesList']).map(alternateFrom)),
    drawProof: drawProofFrom(data['drawProof']),
    log: compact(list(data['log']).map(logFrom)).sort((a, b) => a.index - b.index),
    genesisHash: text(data['genesisHash']),
    headHash: text(data['headHash']),
    drawnAtMs: millisOf(data['drawnAt']),
    cancelReason: textOrNull(data['cancelReason']),
  };
}

export function entryFrom(raw: unknown): RaffleEntry | null {
  if (!isObj(raw)) return null;
  const uid = text(raw['uid']);
  const refCode = text(raw['refCode']);
  if (!uid || !refCode) return null;
  return {
    uid,
    publicName: text(raw['publicName']) || 'Atleta',
    luckyNumber: num(raw['luckyNumber']),
    tickets: Math.max(1, num(raw['tickets'], 1)),
    refCode,
    referralCount: Math.max(0, num(raw['referralCount'])),
    instagramHandle: textOrNull(raw['instagramHandle']),
  };
}

function checkFrom(raw: unknown): RequirementCheck | null {
  if (!isObj(raw)) return null;
  const requirementId = text(raw['requirementId']);
  if (!requirementId) return null;
  const met = raw['met'];
  return {
    requirementId,
    met: typeof met === 'boolean' ? met : null,
    progress: textOrNull(raw['progress']),
  };
}

/** Resposta de `getRaffleEligibility`. */
export function eligibilityFrom(raw: unknown): RaffleEligibility {
  const data = isObj(raw) ? raw : {};
  const entryMode = entryModeOf(data['entryMode']);
  const entry = entryMode === 'everyone' ? null : entryFrom(data['entry']);
  const participating = data['participating'];
  return {
    entryMode,
    checks: compact(list(data['checks']).map(checkFrom)),
    eligible: data['eligible'] === true,
    // Servidor antigo (sem o campo): em `signup`/`selected`, participa quem tem entrada.
    participating: typeof participating === 'boolean' ? participating : entry !== null,
    entry,
  };
}

/** Resposta de `joinRaffle`. Sem entrada válida, a callable não cumpriu o contrato. */
export function joinResultFrom(raw: unknown): JoinRaffleResult {
  const data = isObj(raw) ? raw : {};
  const entry = entryFrom(data['entry']);
  if (!entry) throw new Error('Resposta inesperada do servidor.');
  return { entry, alreadyJoined: data['alreadyJoined'] === true };
}
