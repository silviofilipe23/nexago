import type { PillTone } from '../../ui/pill.component';

/**
 * Sorteio nexaGO para atletas, como o backoffice lê. Contrato (nomes e limites):
 * `docs/superpowers/specs/2026-12-08-sorteio-nexago-atletas-design.md`; o servidor é
 * `functions/src/raffles.ts`. Datas viram milissegundos na leitura.
 */

export const RAFFLE_STATUSES = ['draft', 'open', 'closed', 'drawn', 'cancelled'] as const;
export type RaffleStatus = (typeof RAFFLE_STATUSES)[number];

/**
 * Como os atletas participam. `signup`: o atleta se inscreve. `everyone`: vale para toda a base
 * ativa com o app instalado, sem inscrição (a lista sai na hora do sorteio). `selected`: a equipe
 * escolhe os atletas numa lista; cada escolhido vira uma entrada, com número da sorte e 1 chance.
 * Doc sem o campo = `signup`.
 */
export const ENTRY_MODES = ['signup', 'everyone', 'selected'] as const;
export type EntryMode = (typeof ENTRY_MODES)[number];

/** Sem inscrição pelo atleta (`everyone`, `selected`): sem requisito declarado nem indicação. */
export const isNoSignupMode = (mode: EntryMode): boolean => mode !== 'signup';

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

/** Requisito `gender`: "M" ou "F", conferido no `gender` do cadastro do atleta. */
export const RAFFLE_GENDERS = ['M', 'F'] as const;
export type RaffleGender = (typeof RAFFLE_GENDERS)[number];

/** Mesmos limites de `RAFFLE_LIMITS` (`functions/src/raffle-model.ts`). */
export const RAFFLE_LIMITS = {
  titleMin: 3,
  titleMax: 80,
  descriptionMax: 1000,
  prizesMax: 10,
  prizeNameMax: 80,
  prizeQuantityMax: 20,
  requirementsMax: 10,
  requirementTextMax: 280,
  minCountMax: 50,
  alternatesMax: 10,
  ticketsPerReferralMax: 5,
  maxBonusTicketsMax: 50,
  sportsMax: 10,
  cancelReasonMin: 3,
  cancelReasonMax: 280,
  /** Atletas escolhidos num sorteio `selected`. */
  participantsMax: 2000,
} as const;

/** Link público do sorteio (abre sem login). */
export const RAFFLE_PUBLIC_BASE = 'https://atleta.nexago.com.br/sorteios';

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
  sports: string[] | null;
  state: string | null;
  city: string | null;
  min: number | null;
  beforeMs: number | null;
  handle: string | null;
  url: string | null;
  text: string | null;
  gender: RaffleGender | null;
}

export interface RaffleReferral {
  enabled: boolean;
  ticketsPerReferral: number;
  maxBonusTickets: number;
}

export const DEFAULT_REFERRAL: RaffleReferral = { enabled: false, ticketsPerReferral: 1, maxBonusTickets: 10 };

export type WinnerStatus = 'pending' | 'delivered' | 'disqualified';

export interface RaffleWinner {
  slot: number;
  prizeId: string;
  uid: string;
  publicName: string;
  photoUrl: string | null;
  /** `null` no sorteio `everyone`: sem inscrição não há número da sorte. */
  luckyNumber: number | null;
  tickets: number;
  status: WinnerStatus;
  fromAlternate: boolean;
  reason: string | null;
  resolvedAtMs: number | null;
}

export interface RaffleAlternate {
  uid: string;
  publicName: string;
  photoUrl: string | null;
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
  closesAtMs: number | null;
  drawAtMs: number | null;
  prizes: RafflePrize[];
  requirements: RaffleRequirement[];
  referral: RaffleReferral;
  alternates: number;
  entrantCount: number;
  ticketCount: number;
  winners: RaffleWinner[];
  alternatesList: RaffleAlternate[];
  drawProof: RaffleDrawProof | null;
  log: RaffleLogEntry[];
  headHash: string;
  publishedAtMs: number | null;
  drawnAtMs: number | null;
  cancelReason: string | null;
  createdAtMs: number | null;
  updatedAtMs: number | null;
}

export interface RaffleEntry {
  uid: string;
  displayName: string;
  publicName: string;
  photoUrl: string | null;
  luckyNumber: number;
  tickets: number;
  referralCount: number;
  instagramHandle: string | null;
  createdAtMs: number | null;
}

/** Contato de ganhador/suplente para a entrega (da entrada, ou de `users/{uid}` no `everyone`). */
export interface RaffleContact {
  displayName: string;
  instagramHandle: string | null;
  phone: string | null;
}

type Raw = Record<string, unknown>;

const isObj = (v: unknown): v is Raw => typeof v === 'object' && v !== null && !Array.isArray(v);
const str = (v: unknown): string => (typeof v === 'string' ? v : '');
const strOrNull = (v: unknown): string | null => (typeof v === 'string' && v.trim() ? v : null);
const num = (v: unknown, fallback = 0): number => (typeof v === 'number' && Number.isFinite(v) ? v : fallback);
const numOrNull = (v: unknown): number | null => (typeof v === 'number' && Number.isFinite(v) ? v : null);
const list = (v: unknown): Raw[] => (Array.isArray(v) ? v.filter(isObj) : []);

/** `Timestamp` do Firestore (ou ms, ou `Date`) → ms. */
export function millisOf(value: unknown): number | null {
  if (typeof value === 'number' && Number.isFinite(value)) return value;
  if (value instanceof Date) return value.getTime();
  if (isObj(value) && typeof value['toMillis'] === 'function') {
    return (value['toMillis'] as () => number)();
  }
  return null;
}

function oneOf<T extends string>(value: unknown, options: readonly T[], fallback: T): T {
  return options.includes(value as T) ? (value as T) : fallback;
}

const ALL_KINDS: readonly RequirementKind[] = [...AUTO_REQUIREMENT_KINDS, ...DECLARED_REQUIREMENT_KINDS];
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

function prizeFrom(raw: Raw): RafflePrize {
  return {
    id: str(raw['id']),
    name: str(raw['name']),
    quantity: Math.max(1, num(raw['quantity'], 1)),
    sponsorName: strOrNull(raw['sponsorName']),
    imageUrl: strOrNull(raw['imageUrl']),
  };
}

function requirementFrom(raw: Raw): RaffleRequirement {
  return {
    id: str(raw['id']),
    kind: oneOf(raw['kind'], ALL_KINDS, 'custom'),
    sports: Array.isArray(raw['sports']) ? raw['sports'].filter((s): s is string => typeof s === 'string') : null,
    state: strOrNull(raw['state']),
    city: strOrNull(raw['city']),
    min: numOrNull(raw['min']),
    beforeMs: millisOf(raw['before']),
    handle: strOrNull(raw['handle']),
    url: strOrNull(raw['url']),
    text: strOrNull(raw['text']),
    gender: raw['gender'] === 'M' || raw['gender'] === 'F' ? raw['gender'] : null,
  };
}

function referralFrom(raw: unknown): RaffleReferral {
  if (!isObj(raw)) return DEFAULT_REFERRAL;
  return {
    enabled: raw['enabled'] === true,
    ticketsPerReferral: num(raw['ticketsPerReferral'], DEFAULT_REFERRAL.ticketsPerReferral),
    maxBonusTickets: num(raw['maxBonusTickets'], DEFAULT_REFERRAL.maxBonusTickets),
  };
}

function winnerFrom(raw: Raw, index: number): RaffleWinner {
  return {
    slot: num(raw['slot'], index),
    prizeId: str(raw['prizeId']),
    uid: str(raw['uid']),
    publicName: str(raw['publicName']) || 'Atleta',
    photoUrl: strOrNull(raw['photoUrl']),
    luckyNumber: numOrNull(raw['luckyNumber']),
    tickets: num(raw['tickets'], 1),
    status: oneOf(raw['status'], ['pending', 'delivered', 'disqualified'] as const, 'pending'),
    fromAlternate: raw['fromAlternate'] === true,
    reason: strOrNull(raw['reason']),
    resolvedAtMs: millisOf(raw['resolvedAt']),
  };
}

function alternateFrom(raw: Raw): RaffleAlternate {
  return {
    uid: str(raw['uid']),
    publicName: str(raw['publicName']) || 'Atleta',
    photoUrl: strOrNull(raw['photoUrl']),
    luckyNumber: numOrNull(raw['luckyNumber']),
    tickets: num(raw['tickets'], 1),
    promoted: raw['promoted'] === true,
  };
}

function logFrom(raw: Raw): RaffleLogEntry {
  return {
    index: num(raw['index']),
    atMs: millisOf(raw['at']),
    kind: oneOf(raw['kind'], LOG_KINDS, 'published'),
    uid: strOrNull(raw['uid']),
    prizeId: strOrNull(raw['prizeId']),
    detail: strOrNull(raw['detail']),
    hash: str(raw['hash']),
  };
}

function proofFrom(raw: unknown): RaffleDrawProof | null {
  if (!isObj(raw)) return null;
  return {
    entriesDigest: str(raw['entriesDigest']),
    entrantCount: num(raw['entrantCount']),
    ticketCount: num(raw['ticketCount']),
  };
}

export function raffleFromDoc(id: string, data: Raw): Raffle {
  return {
    id,
    title: str(data['title']),
    description: str(data['description']),
    coverUrl: strOrNull(data['coverUrl']),
    status: oneOf(data['status'], RAFFLE_STATUSES, 'draft'),
    entryMode: oneOf(data['entryMode'], ENTRY_MODES, 'signup'),
    closesAtMs: millisOf(data['closesAt']),
    drawAtMs: millisOf(data['drawAt']),
    prizes: list(data['prizes']).map(prizeFrom),
    requirements: list(data['requirements']).map(requirementFrom),
    referral: referralFrom(data['referral']),
    alternates: num(data['alternates']),
    entrantCount: num(data['entrantCount']),
    ticketCount: num(data['ticketCount']),
    winners: list(data['winners']).map(winnerFrom),
    alternatesList: list(data['alternatesList']).map(alternateFrom),
    drawProof: proofFrom(data['drawProof']),
    log: list(data['log']).map(logFrom),
    headHash: str(data['headHash']),
    publishedAtMs: millisOf(data['publishedAt']),
    drawnAtMs: millisOf(data['drawnAt']),
    cancelReason: strOrNull(data['cancelReason']),
    createdAtMs: millisOf(data['createdAt']),
    updatedAtMs: millisOf(data['updatedAt']),
  };
}

export function entryFromDoc(uid: string, data: Raw): RaffleEntry {
  return {
    uid: str(data['uid']) || uid,
    displayName: str(data['displayName']) || str(data['publicName']) || 'Atleta',
    publicName: str(data['publicName']) || 'Atleta',
    photoUrl: strOrNull(data['photoUrl']),
    luckyNumber: num(data['luckyNumber']),
    tickets: num(data['tickets'], 1),
    referralCount: num(data['referralCount']),
    instagramHandle: strOrNull(data['instagramHandle']),
    createdAtMs: millisOf(data['createdAt']),
  };
}

export function contactFromEntry(entry: RaffleEntry): RaffleContact {
  return { displayName: entry.displayName, instagramHandle: entry.instagramHandle, phone: null };
}

const firstText = (data: Raw, keys: readonly string[]): string | null => {
  for (const k of keys) {
    const v = strOrNull(data[k]);
    if (v) return v.trim();
  }
  return null;
};

/** `users/{uid}` → contato (nome completo, WhatsApp/telefone, Instagram). */
export function contactFromUser(data: Raw): RaffleContact {
  return {
    displayName: firstText(data, ['fullName', 'displayName', 'name', 'nickname']) ?? 'Atleta',
    instagramHandle: firstText(data, ['instagramHandle']),
    phone: firstText(data, ['whatsapp', 'phone', 'phoneNumber']),
  };
}

// ---------- apresentação ----------

export const ENTRY_MODE_LABELS: Record<EntryMode, string> = {
  signup: 'Inscrição',
  everyone: 'Todo mundo',
  selected: 'Atletas escolhidos',
};

export const ENTRY_MODE_DESCRIPTIONS: Record<EntryMode, string> = {
  signup: 'O atleta se inscreve para participar.',
  everyone: 'Vale para todos os atletas ativos, sem inscrição.',
  selected: 'Você escolhe na lista quem participa, sem inscrição.',
};

/** Quem concorre no sorteio `selected` (editor e console). */
export const SELECTED_NOTICE =
  'Concorrem só os atletas que você marcar na lista abaixo, cada um com número da sorte e 1 chance. ' +
  'O atleta não precisa se inscrever; os requisitos abaixo são conferidos de novo na hora do sorteio.';

/** Quem concorre no sorteio `everyone` (editor e console). */
export const EVERYONE_NOTICE =
  'Concorrem todos os atletas ativos com o app nexaGO instalado que cumprem os requisitos abaixo. ' +
  'Não há inscrição nem número da sorte; 1 chance por atleta.';

export const STATUS_LABELS: Record<RaffleStatus, string> = {
  draft: 'Rascunho',
  open: 'Inscrições abertas',
  closed: 'Encerrado',
  drawn: 'Sorteado',
  cancelled: 'Cancelado',
};

export const STATUS_TONES: Record<RaffleStatus, PillTone> = {
  draft: 'dim',
  open: 'green',
  closed: 'yellow',
  drawn: 'orange',
  cancelled: 'red',
};

export const WINNER_STATUS_LABELS: Record<WinnerStatus, string> = {
  pending: 'A entregar',
  delivered: 'Entregue',
  disqualified: 'Desclassificado',
};

export const LOG_KIND_LABELS: Record<RaffleLogKind, string> = {
  published: 'publicado',
  closed: 'inscrições encerradas',
  drawn: 'sorteado',
  skipped: 'pulado',
  delivered: 'entregue',
  disqualified: 'desclassificado',
  promoted: 'suplente promovido',
  cancelled: 'cancelado',
};

export function publicLink(raffleId: string): string {
  return `${RAFFLE_PUBLIC_BASE}/${raffleId}`;
}

/** Número da sorte com 4 dígitos ("0427"); sem número (sorteio `everyone`), vazio. */
export function padLucky(n: number | null): string {
  return n === null ? '' : String(Math.max(0, Math.trunc(n))).padStart(4, '0');
}

const countText = (n: number): string => n.toLocaleString('pt-BR');

/**
 * Coluna "Participantes" da lista. Rascunho: "—". `everyone`: "Todos" até o sorteio; depois, quantos
 * concorreram (`drawProof.entrantCount`).
 */
export function participantsCell(r: Pick<Raffle, 'status' | 'entryMode' | 'entrantCount' | 'drawProof'>): string {
  if (r.status === 'draft') return '—';
  if (r.entryMode === 'everyone') return r.drawProof ? countText(r.drawProof.entrantCount) : 'Todos';
  return countText(r.entrantCount);
}

/** Coluna "Chances": como a de participantes (no `everyone`, 1 chance cada). */
export function chancesCell(r: Pick<Raffle, 'status' | 'entryMode' | 'ticketCount' | 'drawProof'>): string {
  if (r.status === 'draft') return '—';
  if (r.entryMode === 'everyone') return r.drawProof ? countText(r.drawProof.ticketCount) : 'Todos';
  return countText(r.ticketCount);
}

export function totalWinners(prizes: readonly Pick<RafflePrize, 'quantity'>[]): number {
  return prizes.reduce((sum, p) => sum + p.quantity, 0);
}

/** "1 × Raquete" / "3 itens · 4 ganhadores". */
export function prizeSummary(prizes: readonly RafflePrize[]): string {
  if (prizes.length === 0) return 'Sem prêmio';
  const winners = totalWinners(prizes);
  if (prizes.length === 1) return `${prizes[0]!.quantity} × ${prizes[0]!.name}`;
  return `${prizes.length} itens · ${winners} ${winners === 1 ? 'ganhador' : 'ganhadores'}`;
}

/** Capa do sorteio; sem capa, a foto do primeiro prêmio que tiver uma (como as telas do atleta). */
export function coverOf(raffle: Pick<Raffle, 'coverUrl' | 'prizes'>): string | null {
  return raffle.coverUrl ?? raffle.prizes.find((p) => p.imageUrl)?.imageUrl ?? null;
}

export type RaffleFilter = RaffleStatus | 'all';

export function statusCounts(raffles: readonly Raffle[]): Record<RaffleFilter, number> {
  const counts: Record<RaffleFilter, number> = { all: raffles.length, draft: 0, open: 0, closed: 0, drawn: 0, cancelled: 0 };
  for (const r of raffles) counts[r.status] += 1;
  return counts;
}

export function filterRaffles(raffles: readonly Raffle[], filter: RaffleFilter): Raffle[] {
  return filter === 'all' ? [...raffles] : raffles.filter((r) => r.status === filter);
}

const DATE_TIME = new Intl.DateTimeFormat('pt-BR', {
  timeZone: 'America/Sao_Paulo',
  day: '2-digit',
  month: '2-digit',
  year: 'numeric',
  hour: '2-digit',
  minute: '2-digit',
});

const DATE_ONLY = new Intl.DateTimeFormat('pt-BR', {
  timeZone: 'America/Sao_Paulo',
  day: '2-digit',
  month: '2-digit',
  year: 'numeric',
});

/** "20/12/2026 · 23:59" (horário de Brasília); sem data, "—". */
export function formatDateTime(ms: number | null): string {
  if (ms === null) return '—';
  return DATE_TIME.format(new Date(ms)).replace(', ', ' · ').replace(' às ', ' · ');
}

/** "01/12/2026" (horário de Brasília). */
export function formatDate(ms: number | null): string {
  return ms === null ? '—' : DATE_ONLY.format(new Date(ms));
}

/** Iniciais para o avatar sem foto. */
export function initialsOf(name: string): string {
  const parts = name.replace(/\./g, '').trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return '·';
  const first = parts[0]!.charAt(0);
  const last = parts.length > 1 ? parts[parts.length - 1]!.charAt(0) : '';
  return (first + last).toUpperCase();
}

/** Hash longo encurtado para leitura: "8f3a…c21e". */
export function shortHash(hash: string): string {
  return hash.length > 12 ? `${hash.slice(0, 4)}…${hash.slice(-4)}` : hash;
}
