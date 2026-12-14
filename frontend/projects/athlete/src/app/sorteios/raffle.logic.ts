import { sportLabelForCode } from '../data/sport-catalog';
import {
  APP_INSTALLED_CHECK_ID,
  DECLARED_REQUIREMENT_KINDS,
  INSTAGRAM_REQUIREMENT_KINDS,
  type EntryMode,
  type Raffle,
  type RaffleEligibility,
  type RaffleEntry,
  type RaffleLogKind,
  type RafflePrize,
  type RaffleReferral,
  type RaffleRequirement,
  type RaffleWinner,
  type RequirementCheck,
  type RequirementKind,
  type WinnerStatus,
} from './raffle.model';

/**
 * Regras de tela do sorteio nexaGO: rótulos dos requisitos (iguais no app e no backoffice), estado
 * do sorteio, contagem regressiva, indicação (`?ref=`), chances e erros das callables. Puro.
 */

export const ATHLETE_PORTAL_ORIGIN = 'https://atleta.nexago.com.br';
/** A página "Baixar o app" do site: leva cada aparelho à loja certa (`projects/site`, `/baixar`). */
export const APP_DOWNLOAD_URL = 'https://nexago.com.br/baixar';
const TIME_ZONE = 'America/Sao_Paulo';
const RAFFLE_ID_PATTERN = /^[A-Za-z0-9]{10}$/;
const REF_CODE_PATTERN = /^[A-Z0-9]{6}$/;
const INSTAGRAM_PATTERN = /^[a-z0-9._]{1,30}$/;
const LUCKY_NUMBER_DIGITS = 4;
const MINUTE_MS = 60_000;
const HOUR_MS = 60 * MINUTE_MS;
const DAY_MS = 24 * HOUR_MS;

// ── requisitos ────────────────────────────────────────────────────────────────

export function isDeclaredKind(kind: RequirementKind): boolean {
  return (DECLARED_REQUIREMENT_KINDS as readonly string[]).includes(kind);
}

/** Algum declarado que a equipe confere pelo Instagram (seguir, postar, comentar). */
export function needsInstagram(requirements: readonly RaffleRequirement[]): boolean {
  return requirements.some((r) => INSTAGRAM_REQUIREMENT_KINDS.includes(r.kind));
}

/** "1 torneio", "1.284 atletas". */
function plural(n: number, one: string, many: string): string {
  return `${n.toLocaleString('pt-BR')} ${n === 1 ? one : many}`;
}

/** "a, b ou c". */
function joinOr(items: readonly string[]): string {
  if (items.length <= 1) return items[0] ?? '';
  return `${items.slice(0, -1).join(', ')} ou ${items[items.length - 1]}`;
}

function sportName(code: string): string {
  const label = sportLabelForCode(code) || code;
  return label.charAt(0).toLowerCase() + label.slice(1);
}

/** dd/mm/aaaa no fuso de Brasília. */
export function formatDate(ms: number): string {
  return new Intl.DateTimeFormat('pt-BR', {
    timeZone: TIME_ZONE,
    day: '2-digit',
    month: '2-digit',
    year: 'numeric',
  }).format(new Date(ms));
}

/** "21/12, às 20h" ou "21/12, às 20h30" no fuso de Brasília. */
export function formatDayTime(ms: number): string {
  const parts = new Intl.DateTimeFormat('pt-BR', {
    timeZone: TIME_ZONE,
    day: '2-digit',
    month: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    hourCycle: 'h23',
  }).formatToParts(new Date(ms));
  const part = (type: Intl.DateTimeFormatPartTypes) => parts.find((p) => p.type === type)?.value ?? '';
  const minute = part('minute');
  return `${part('day')}/${part('month')}, às ${part('hour')}h${minute === '00' ? '' : minute}`;
}

/** Texto do requisito, igual nos três clientes (tabela do contrato). */
export function requirementLabel(req: RaffleRequirement): string {
  switch (req.kind) {
    case 'profile_complete':
      return 'Ter cadastro completo no nexaGO';
    case 'phone_verified':
      return 'Ter o telefone verificado';
    case 'sport':
      return `Jogar ${joinOr(req.sports.map(sportName))}`;
    case 'location':
      return req.city ? `Morar em ${req.city}/${req.state ?? ''}` : `Morar no ${req.state ?? ''}`;
    case 'min_tournaments': {
      const min = req.min ?? 1;
      return `Ter jogado ${plural(min, 'torneio', 'torneios')} pelo nexaGO`;
    }
    case 'min_bookings': {
      const min = req.min ?? 1;
      return `Ter feito ${plural(min, 'reserva', 'reservas')} de quadra pelo nexaGO`;
    }
    case 'account_before':
      return `Ter conta no nexaGO criada até ${req.beforeMs === null ? '—' : formatDate(req.beforeMs)}`;
    case 'gender':
      if (req.gender === 'F') return 'Ser do gênero feminino no cadastro';
      return req.gender === 'M' ? 'Ser do gênero masculino no cadastro' : 'Ter o gênero informado no cadastro';
    case 'follow':
      return `Seguir ${req.handle ?? ''}`;
    case 'post_tag':
      return `Postar e marcar ${req.handle ?? ''}`;
    case 'comment':
      return req.url ? `Comentar no post (${req.url})` : 'Comentar no post';
    case 'custom':
      return req.text ?? '';
  }
}

/** O mesmo rótulo, sem o link cru do post no meio da frase (a tela mostra o link à parte). */
export function requirementTitle(req: RaffleRequirement): string {
  return req.kind === 'comment' ? 'Comentar no post' : requirementLabel(req);
}

/** Observação da equipe (`text`) nos requisitos que não são `custom`. */
export function requirementNote(req: RaffleRequirement): string | null {
  return req.kind === 'custom' ? null : req.text;
}

export interface RequirementLink {
  href: string;
  label: string;
}

/** Onde o atleta cumpre o declarado: o perfil no Instagram ou o post para comentar. */
export function requirementLink(req: RaffleRequirement): RequirementLink | null {
  if ((req.kind === 'follow' || req.kind === 'post_tag') && req.handle) {
    const bare = req.handle.replace(/^@/, '');
    return INSTAGRAM_PATTERN.test(bare.toLowerCase())
      ? { href: `https://instagram.com/${bare}`, label: 'Abrir Instagram' }
      : null;
  }
  if (req.kind === 'comment' && req.url && /^https:\/\//i.test(req.url)) {
    return { href: req.url, label: 'Abrir o post' };
  }
  return null;
}

/** `app`: baixar o app (item implícito do sorteio `everyone`). */
export type RequirementAction = 'profile' | 'phone' | 'tournaments' | 'bookings' | 'sports' | 'app';

/** Rótulo do item `app_installed` que o servidor devolve em `everyone` (igual nos três clientes). */
export const APP_INSTALLED_LABEL = 'Ter o app nexaGO instalado';

/** Requisito automático que o atleta ainda pode cumprir por aqui: a tela leva até o lugar certo. */
export function requirementAction(kind: RequirementKind): RequirementAction | null {
  switch (kind) {
    case 'profile_complete':
      return 'profile';
    case 'phone_verified':
      return 'phone';
    case 'min_tournaments':
      return 'tournaments';
    case 'min_bookings':
      return 'bookings';
    case 'sport':
      return 'sports';
    default:
      return null;
  }
}

export interface RequirementRow {
  /** Id do requisito, ou `app_installed` no item implícito do `everyone`. */
  id: string;
  /** `null` no item implícito `app_installed`. */
  requirement: RaffleRequirement | null;
  title: string;
  note: string | null;
  declared: boolean;
  /** Só automáticos: `null` enquanto a checagem não chegou (deslogado ou carregando). */
  met: boolean | null;
  progress: string | null;
  link: RequirementLink | null;
  action: RequirementAction | null;
}

/**
 * Linhas da lista de requisitos, com a checagem do servidor quando houver. Em `everyone`, o app
 * instalado vale sempre: entra como último item, mesmo sem checagem (visitante).
 */
export function requirementRows(
  requirements: readonly RaffleRequirement[],
  checks: readonly RequirementCheck[] | null,
  entryMode: EntryMode = 'signup',
): RequirementRow[] {
  const byId = new Map((checks ?? []).map((c) => [c.requirementId, c]));
  const rows: RequirementRow[] = requirements.map((requirement) => {
    const declared = isDeclaredKind(requirement.kind);
    const check = byId.get(requirement.id);
    const met = declared ? null : (check?.met ?? null);
    return {
      id: requirement.id,
      requirement,
      title: requirementTitle(requirement),
      note: requirementNote(requirement),
      declared,
      met,
      progress: check?.progress ?? null,
      link: requirementLink(requirement),
      action: met === false ? requirementAction(requirement.kind) : null,
    };
  });
  if (entryMode !== 'everyone') return rows;
  const appMet = byId.get(APP_INSTALLED_CHECK_ID)?.met ?? null;
  return [
    ...rows,
    {
      id: APP_INSTALLED_CHECK_ID,
      requirement: null,
      title: APP_INSTALLED_LABEL,
      note: null,
      declared: false,
      met: appMet,
      progress: null,
      link: null,
      action: appMet === false ? 'app' : null,
    },
  ];
}

// ── modalidade "todo mundo" ───────────────────────────────────────────────────

export const EVERYONE_EXPLAINER =
  'Este sorteio vale para todos os atletas nexaGO ativos com o app instalado — não precisa se inscrever.';

/** Etiqueta da modalidade na lista de sorteios. */
export const ENTRY_MODE_TAGS: Readonly<Record<EntryMode, string>> = {
  signup: 'Inscrição',
  everyone: 'Todo mundo',
  selected: 'Atletas escolhidos',
};

/** Só `signup` tem inscrição (o botão "Participar"); nas outras, quem concorre não se inscreve. */
export function hasSignup(entryMode: EntryMode): boolean {
  return entryMode === 'signup';
}

/** Quem cumpre os requisitos mas não concluiu o cadastro fica fora da base ativa. */
export const PROFILE_INCOMPLETE_LABEL = 'Concluir seu cadastro no nexaGO';

export interface EveryoneStatus {
  participating: boolean;
  /** Títulos do que falta, na ordem da lista (o cadastro incompleto por último). */
  missing: string[];
  /** Cumpre os requisitos, mas o cadastro não está concluído. */
  profileIncomplete: boolean;
}

/** "Você está concorrendo" ou o que ainda falta, a partir das linhas e da checagem do servidor. */
export function everyoneStatus(
  rows: readonly RequirementRow[],
  eligibility: Pick<RaffleEligibility, 'eligible' | 'participating'>,
): EveryoneStatus {
  if (eligibility.participating) return { participating: true, missing: [], profileIncomplete: false };
  const missing = rows.filter((row) => row.met === false).map((row) => row.title);
  const profileIncomplete = eligibility.eligible;
  return {
    participating: false,
    missing: profileIncomplete ? [...missing, PROFILE_INCOMPLETE_LABEL] : missing,
    profileIncomplete,
  };
}

function lowerFirst(value: string): string {
  return value.charAt(0).toLowerCase() + value.slice(1);
}

/** "a, b e c". */
function joinAnd(items: readonly string[]): string {
  if (items.length <= 1) return items[0] ?? '';
  return `${items.slice(0, -1).join(', ')} e ${items[items.length - 1]}`;
}

// ── modalidade "atletas escolhidos" ──────────────────────────────────────────

export const SELECTED_EXPLAINER = 'Este sorteio é só para atletas convidados pela equipe nexaGO.';
export const SELECTED_INCLUDED_NOTICE = 'Você foi incluído neste sorteio pela equipe nexaGO.';

export interface SelectedStatus {
  /** Foi escolhido (tem entrada): o número da sorte aparece no card da entrada. */
  included: boolean;
  message: string;
}

/** `selected`: "foi incluído pela equipe" ou "só para convidados". `null` fora dessa modalidade. */
export function selectedStatus(
  eligibility: Pick<RaffleEligibility, 'entryMode' | 'participating' | 'entry'>,
): SelectedStatus | null {
  if (eligibility.entryMode !== 'selected') return null;
  const included = eligibility.participating || eligibility.entry !== null;
  return { included, message: included ? SELECTED_INCLUDED_NOTICE : SELECTED_EXPLAINER };
}

/** "Ainda falta: ter o app nexaGO instalado e concluir seu cadastro no nexaGO." */
export function stillMissingText(missing: readonly string[]): string {
  if (missing.length === 0) return 'Ainda falta cumprir os requisitos do sorteio.';
  return `Ainda falta: ${joinAnd(missing.map(lowerFirst))}.`;
}

export interface EntrantsStat {
  label: string;
  value: string;
}

/**
 * O número de quem concorre no topo. `signup`: inscritos. `everyone`: antes do sorteio "Vale para
 * todos" (a base só é lida na hora); depois, o total que concorreu (`drawProof.entrantCount`).
 */
export function entrantsStat(
  raffle: Pick<Raffle, 'entryMode' | 'entrantCount' | 'drawProof'>,
  state: RaffleViewState,
): EntrantsStat {
  if (raffle.entryMode !== 'everyone') {
    return { label: 'Participando', value: raffle.entrantCount.toLocaleString('pt-BR') };
  }
  if (state === 'drawn' && raffle.drawProof) {
    return { label: 'Concorreram', value: plural(raffle.drawProof.entrantCount, 'atleta', 'atletas') };
  }
  return { label: 'Participação', value: 'Vale para todos' };
}

/** "Concorreram 812 atletas" (só `everyone` sorteado). */
export function competitorsLabel(raffle: Pick<Raffle, 'entryMode' | 'drawProof'>): string | null {
  if (raffle.entryMode !== 'everyone' || !raffle.drawProof) return null;
  const count = raffle.drawProof.entrantCount;
  return `${count === 1 ? 'Concorreu' : 'Concorreram'} ${plural(count, 'atleta', 'atletas')}`;
}

// ── estado do sorteio ─────────────────────────────────────────────────────────

/** `awaiting_draw`: inscrições encerradas (pelo prazo ou pela equipe), resultado ainda não saiu. */
export type RaffleViewState = 'open' | 'awaiting_draw' | 'drawn' | 'cancelled' | 'unavailable';

export function raffleViewState(raffle: Pick<Raffle, 'status' | 'closesAtMs'>, nowMs: number): RaffleViewState {
  switch (raffle.status) {
    case 'open':
      return raffle.closesAtMs > nowMs ? 'open' : 'awaiting_draw';
    case 'closed':
      return 'awaiting_draw';
    case 'drawn':
      return 'drawn';
    case 'cancelled':
      return 'cancelled';
    default:
      return 'unavailable';
  }
}

export const VIEW_STATE_LABELS: Readonly<Record<RaffleViewState, string>> = {
  open: 'Inscrições abertas',
  awaiting_draw: 'Aguardando o sorteio',
  drawn: 'Resultado saiu',
  cancelled: 'Sorteio cancelado',
  unavailable: 'Indisponível',
};

/** Sem inscrição, "Inscrições abertas" não faz sentido: `everyone`/`selected` aberto é "Sorteio aberto". */
export function viewStateLabel(state: RaffleViewState, entryMode: EntryMode): string {
  return !hasSignup(entryMode) && state === 'open' ? 'Sorteio aberto' : VIEW_STATE_LABELS[state];
}

/** "12d 04h", "3h 20min", "45min"; `null` quando o prazo já passou. */
export function countdownLabel(closesAtMs: number, nowMs: number): string | null {
  const diff = closesAtMs - nowMs;
  if (diff <= 0) return null;
  const days = Math.floor(diff / DAY_MS);
  const hours = Math.floor((diff % DAY_MS) / HOUR_MS);
  const minutes = Math.max(1, Math.floor((diff % HOUR_MS) / MINUTE_MS));
  if (days > 0) return `${days}d ${String(hours).padStart(2, '0')}h`;
  if (hours > 0) return `${hours}h ${String(minutes).padStart(2, '0')}min`;
  return `${minutes}min`;
}

/** Imagem do topo: a capa; sem capa, a foto do primeiro prêmio que tiver uma. */
export function heroImage(raffle: Pick<Raffle, 'coverUrl' | 'prizes'>): string | null {
  return raffle.coverUrl ?? raffle.prizes.find((p) => p.imageUrl)?.imageUrl ?? null;
}

/** "3 prêmios · 4 ganhadores". */
export function prizesSummary(prizes: readonly RafflePrize[]): string {
  const winners = prizes.reduce((sum, p) => sum + p.quantity, 0);
  return `${plural(prizes.length, 'prêmio', 'prêmios')} · ${plural(winners, 'ganhador', 'ganhadores')}`;
}

/** Abertos primeiro (o que fecha antes no topo), depois aguardando, depois os sorteados mais novos. */
export function sortRafflesForList<T extends Pick<Raffle, 'status' | 'closesAtMs' | 'drawnAtMs'>>(
  raffles: readonly T[],
  nowMs: number,
): T[] {
  const rank: Record<RaffleViewState, number> = { open: 0, awaiting_draw: 1, drawn: 2, cancelled: 3, unavailable: 4 };
  return [...raffles].sort((a, b) => {
    const sa = raffleViewState(a, nowMs);
    const sb = raffleViewState(b, nowMs);
    if (sa !== sb) return rank[sa] - rank[sb];
    if (sa === 'drawn') return (b.drawnAtMs ?? b.closesAtMs) - (a.drawnAtMs ?? a.closesAtMs);
    return a.closesAtMs - b.closesAtMs;
  });
}

// ── resultado ─────────────────────────────────────────────────────────────────

export const WINNER_STATUS_LABELS: Readonly<Record<WinnerStatus, string>> = {
  pending: 'Ganhou',
  delivered: 'Entregue',
  disqualified: 'Desclassificado',
};

export interface WinnerRow {
  winner: RaffleWinner;
  prize: RafflePrize | null;
}

export function winnerRows(raffle: Pick<Raffle, 'winners' | 'prizes'>): WinnerRow[] {
  const prizes = new Map(raffle.prizes.map((p) => [p.id, p]));
  return raffle.winners.map((winner) => ({ winner, prize: prizes.get(winner.prizeId) ?? null }));
}

/** O que este atleta ganhou (desclassificado não conta). */
export function myWinnings(raffle: Pick<Raffle, 'winners' | 'prizes'>, uid: string | null): WinnerRow[] {
  if (!uid) return [];
  return winnerRows(raffle).filter((row) => row.winner.uid === uid && row.winner.status !== 'disqualified');
}

export const LOG_KIND_LABELS: Readonly<Record<RaffleLogKind, string>> = {
  published: 'Publicado',
  closed: 'Inscrições encerradas',
  drawn: 'Ganhador sorteado',
  skipped: 'Pulado (perdeu requisito)',
  delivered: 'Prêmio entregue',
  disqualified: 'Desclassificado',
  promoted: 'Suplente promovido',
  cancelled: 'Cancelado',
};

export function initialsOf(name: string): string {
  const parts = name.replace(/\./g, '').trim().split(/\s+/).filter(Boolean);
  const first = parts[0]?.[0] ?? '';
  const last = parts.length > 1 ? (parts[parts.length - 1]?.[0] ?? '') : '';
  return (first + last).toUpperCase() || 'AT';
}

// ── participação ──────────────────────────────────────────────────────────────

export function formatLuckyNumber(n: number): string {
  return String(Math.max(0, Math.trunc(n))).padStart(LUCKY_NUMBER_DIGITS, '0');
}

/** Número da sorte de ganhador/suplente; `null` no `everyone` (nada de "0000" na tela). */
export function optionalLuckyNumber(n: number | null | undefined): string | null {
  return typeof n === 'number' && Number.isFinite(n) ? formatLuckyNumber(n) : null;
}

export function isValidRaffleId(id: string | null | undefined): id is string {
  return typeof id === 'string' && RAFFLE_ID_PATTERN.test(id);
}

/** `?ref=` do link pessoal: 6 caracteres [A-Z0-9]; qualquer outra coisa é ignorada. */
export function normalizeRefCode(raw: string | null | undefined): string | null {
  const code = (raw ?? '').trim().toUpperCase();
  return REF_CODE_PATTERN.test(code) ? code : null;
}

export interface InstagramInput {
  /** `@perfil` normalizado, ou `null` com o campo vazio. */
  handle: string | null;
  valid: boolean;
}

/** Mesma régua do servidor: sem `@`, minúsculo, só letras, números, ponto e sublinhado. */
export function parseInstagramInput(raw: string | null | undefined): InstagramInput {
  const bare = (raw ?? '').trim().replace(/^@/, '').toLowerCase();
  if (!bare) return { handle: null, valid: false };
  return INSTAGRAM_PATTERN.test(bare) ? { handle: `@${bare}`, valid: true } : { handle: null, valid: false };
}

export interface JoinReadiness {
  ready: boolean;
  /** Automáticos que faltam + declarados sem confirmar. */
  missing: number;
  needsInstagram: boolean;
  instagramOk: boolean;
}

export function joinReadiness(
  requirements: readonly RaffleRequirement[],
  checks: readonly RequirementCheck[],
  confirmed: ReadonlySet<string>,
  instagram: string,
): JoinReadiness {
  const met = new Map(checks.map((c) => [c.requirementId, c.met]));
  const missing = requirements.filter((r) =>
    isDeclaredKind(r.kind) ? !confirmed.has(r.id) : met.get(r.id) !== true,
  ).length;
  const wantsInstagram = needsInstagram(requirements);
  const instagramOk = !wantsInstagram || parseInstagramInput(instagram).valid;
  return { ready: missing === 0 && instagramOk, missing, needsInstagram: wantsInstagram, instagramOk };
}

/** "Falta 1 requisito" / "Faltam 3 requisitos". */
export function missingLabel(missing: number): string {
  return missing === 1 ? 'Falta 1 requisito' : `Faltam ${missing} requisitos`;
}

// ── indicação ─────────────────────────────────────────────────────────────────

const REF_STORAGE_PREFIX = 'nexago-raffle-ref:';

type RefStorage = Pick<Storage, 'getItem' | 'setItem'>;

function sessionStore(): RefStorage | null {
  try {
    return typeof sessionStorage === 'undefined' ? null : sessionStorage;
  } catch {
    return null;
  }
}

/**
 * O `ref` que vale para este sorteio: o do link (guardado na sessão, para sobreviver à ida e volta do
 * login/cadastro) ou, sem ele na URL, o que ficou guardado.
 */
export function resolveRaffleRef(
  raffleId: string,
  queryRef: string | null | undefined,
  storage: RefStorage | null = sessionStore(),
): string | null {
  const key = `${REF_STORAGE_PREFIX}${raffleId}`;
  const fromQuery = normalizeRefCode(queryRef);
  try {
    if (fromQuery) {
      storage?.setItem(key, fromQuery);
      return fromQuery;
    }
    return normalizeRefCode(storage?.getItem(key));
  } catch {
    return fromQuery;
  }
}

export function raffleUrl(raffleId: string, refCode?: string | null): string {
  const base = `${ATHLETE_PORTAL_ORIGIN}/sorteios/${raffleId}`;
  return refCode ? `${base}?ref=${encodeURIComponent(refCode)}` : base;
}

/** Caminho interno de volta ao sorteio (o `redirect` do login/cadastro), com o `ref` preservado. */
export function raffleReturnPath(raffleId: string, refCode: string | null): string {
  return refCode ? `/sorteios/${raffleId}?ref=${encodeURIComponent(refCode)}` : `/sorteios/${raffleId}`;
}

export function raffleShareText(title: string, url: string): string {
  return `Tô participando do sorteio "${title}" no nexaGO. Entra pelo meu link: ${url}`;
}

export function whatsappShareUrl(textToShare: string): string {
  return `https://wa.me/?text=${encodeURIComponent(textToShare)}`;
}

/** "Cada amigo que entrar pelo seu link vale +1 chance para você, até 10 chances extras." */
export function referralExplanation(referral: RaffleReferral): string {
  const per = plural(referral.ticketsPerReferral, 'chance', 'chances');
  const max = plural(referral.maxBonusTickets, 'chance extra', 'chances extras');
  return `Cada amigo que entrar pelo seu link vale +${per} para você, até ${max}.`;
}

/** "1 por participar + 2 de amigos que entraram pelo seu link. Ainda dá para ganhar mais 8." */
export function ticketsExplanation(entry: Pick<RaffleEntry, 'tickets'>, referral: RaffleReferral): string {
  if (!referral.enabled) return '1 por participar.';
  const bonus = Math.max(0, entry.tickets - 1);
  const remaining = Math.max(0, referral.maxBonusTickets - bonus);
  const head =
    bonus > 0 ? `1 por participar + ${bonus} de amigos que entraram pelo seu link.` : '1 por participar.';
  return remaining > 0 ? `${head} Ainda dá para ganhar mais ${remaining}.` : `${head} Você chegou ao máximo de chances extras.`;
}

// ── erros das callables ───────────────────────────────────────────────────────

export type JoinErrorReason =
  | 'not_open'
  | 'closed'
  | 'requirements_unmet'
  | 'missing_declarations'
  | 'missing_instagram'
  | 'no_signup_needed'
  | 'invite_only';

const JOIN_REASON_MESSAGES: Readonly<Record<JoinErrorReason, string>> = {
  not_open: 'Este sorteio não está aberto.',
  closed: 'As inscrições deste sorteio já encerraram.',
  requirements_unmet: 'Você ainda não cumpre todos os requisitos.',
  missing_declarations: 'Confirme todos os requisitos para entrar.',
  missing_instagram: 'Informe seu @ do Instagram para a equipe conferir.',
  no_signup_needed: 'Este sorteio vale para todos os atletas nexaGO: não precisa se inscrever.',
  invite_only: SELECTED_EXPLAINER,
};

function errorCode(error: unknown): string {
  const code = (error as { code?: unknown } | null)?.code;
  return typeof code === 'string' ? code.replace(/^functions\//, '') : '';
}

function errorDetails(error: unknown): Record<string, unknown> | null {
  const details = (error as { details?: unknown } | null)?.details;
  return details != null && typeof details === 'object' ? (details as Record<string, unknown>) : null;
}

export function joinErrorReason(error: unknown): JoinErrorReason | null {
  if (errorCode(error) !== 'failed-precondition') return null;
  const reason = errorDetails(error)?.['reason'];
  return typeof reason === 'string' && reason in JOIN_REASON_MESSAGES ? (reason as JoinErrorReason) : null;
}

/** Mensagem que o `HttpsError` traz, quando é frase de verdade (e não "NOT FOUND", "internal"). */
function serverSentence(message: unknown): string | null {
  if (typeof message !== 'string') return null;
  const detail = message
    .replace(/^Firebase:\s*/i, '')
    .replace(/\s*\(functions\/[^)]+\)\.?\s*$/i, '')
    .trim();
  if (detail.length < 6 || !/\s/.test(detail) || detail === detail.toUpperCase()) return null;
  if (/exception|error|undefined|null|[[\]{}_]/i.test(detail)) return null;
  return detail;
}

const SENTENCE_CODES = new Set(['invalid-argument', 'failed-precondition', 'not-found', 'permission-denied']);

/** Erro de callable ou leitura para a tela: frase pronta, nunca o erro cru. */
export function raffleErrorMessage(error: unknown, fallback: string): string {
  const reason = joinErrorReason(error);
  if (reason) return JOIN_REASON_MESSAGES[reason];
  const code = errorCode(error);
  if (code === 'unauthenticated') return 'Sua sessão expirou. Entre de novo para continuar.';
  if (code === 'unavailable' || code === 'deadline-exceeded') {
    return 'Sem conexão com o servidor. Confira sua internet e tente de novo.';
  }
  if (!SENTENCE_CODES.has(code)) return fallback;
  return serverSentence((error as { message?: unknown } | null)?.message) ?? fallback;
}
