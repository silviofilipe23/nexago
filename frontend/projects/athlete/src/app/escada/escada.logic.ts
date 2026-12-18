/**
 * Ranking Escada no portal do atleta (spec `2026-12-17-ranking-escada-design.md`, passo 5).
 *
 * Funções puras da página pública do ranking e do convite: a lista da divisão com o grupo da
 * rodada e a seta de movimento, o histórico por rodada, o resumo do calendário e as mensagens de
 * erro da callable `ladderAthleteAction` (`join`). Quem decide quem entra e em que posição é o
 * servidor (`joinLadderCore`).
 */
import {
  LADDER_TIMEZONE,
  type LadderEntry,
  type LadderGroupRef,
  type LadderHistoryItem,
  type LadderRound,
  type LadderSummary,
} from '@nexago/ladders';

export type MoveTone = 'up' | 'down' | 'same';

export interface LadderMove {
  /** Deslocamento na lista; negativo sobe (como o servidor grava). */
  delta: number;
  walkover: boolean;
  tone: MoveTone;
  label: string;
}

export interface LadderRankRow {
  entryId: string;
  uid: string | null;
  position: number | null;
  name: string;
  initials: string;
  photoUrl: string | null;
  category: string;
  /** Grupo na rodada em andamento; `null` fora de grupo. */
  groupIndex: number | null;
  /** Movimento da última rodada fechada. */
  move: LadderMove | null;
  invited: boolean;
  isMe: boolean;
  history: readonly HistoryLine[];
}

export interface HistoryLine {
  round: number;
  text: string;
  move: LadderMove | null;
}

/** Quem aparece no ranking público: ativos e convidados (desistentes e excluídos saem). */
function isListed(entry: LadderEntry): boolean {
  return entry.status === 'active' || entry.status === 'invited';
}

export function initialsOf(name: string): string {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  const first = parts[0]?.[0] ?? '';
  const last = parts.length > 1 ? (parts[parts.length - 1]?.[0] ?? '') : '';
  return (first + last).toUpperCase() || '?';
}

export function moveOf(delta: number | null, walkover: boolean): LadderMove | null {
  if (delta === null) return null;
  if (delta < 0) return { delta, walkover, tone: 'up', label: `▲ ${-delta}` };
  if (delta > 0) return { delta, walkover, tone: 'down', label: `▼ ${delta}` };
  return { delta, walkover, tone: 'same', label: '=' };
}

/** Para leitor de tela: a seta sozinha não diz nada. */
export function moveAriaLabel(delta: number): string {
  if (delta === 0) return 'Manteve a posição';
  const n = Math.abs(delta);
  const places = n === 1 ? 'posição' : 'posições';
  return delta < 0 ? `Subiu ${n} ${places}` : `Desceu ${n} ${places}`;
}

function lastClosed(entry: LadderEntry): LadderHistoryItem | null {
  return entry.history.length ? entry.history[entry.history.length - 1]! : null;
}

export function historyText(item: LadderHistoryItem): string {
  const group = item.group !== null ? `Grupo ${item.group}` : null;
  switch (item.outcome) {
    case 'walkover':
      return [group, 'W.O.'].filter(Boolean).join(' · ');
    case 'not_played':
      return [group, 'jogo não aconteceu'].filter(Boolean).join(' · ');
    case 'idle':
      return 'Sem grupo nesta rodada';
    default:
      return [group, item.place !== null ? `${item.place}º do grupo` : null].filter(Boolean).join(' · ');
  }
}

/** Da rodada mais recente para a mais antiga. */
export function historyLines(entry: LadderEntry): HistoryLine[] {
  return [...entry.history].reverse().map((item) => ({
    round: item.round,
    text: historyText(item),
    move: item.outcome === 'idle' ? null : moveOf(item.delta, item.walkover),
  }));
}

/** `uid → índice do grupo` na rodada pedida. */
export function groupIndexByUid(groups: readonly LadderGroupRef[], round: number): ReadonlyMap<string, number> {
  const out = new Map<string, number>();
  for (const group of groups) {
    if (group.round !== round) continue;
    for (const uid of group.athleteIds) out.set(uid, group.index);
  }
  return out;
}

function byPosition(x: LadderEntry, y: LadderEntry): number {
  if (x.position !== null && y.position !== null) return x.position - y.position;
  if (x.position !== null) return -1;
  if (y.position !== null) return 1;
  return x.name.localeCompare(y.name, 'pt-BR');
}

export interface RankFilter {
  divisionId: string;
  /** `null` = todas as categorias. */
  category: string | null;
  groups: readonly LadderGroupRef[];
  currentRound: number;
  uid: string | null;
}

export function rankRows(entries: readonly LadderEntry[], filter: RankFilter): LadderRankRow[] {
  const groupOf = groupIndexByUid(filter.groups, filter.currentRound);
  return entries
    .filter((e) => isListed(e) && e.divisionId === filter.divisionId)
    .filter((e) => filter.category === null || e.category === filter.category)
    .sort(byPosition)
    .map((e) => {
      const last = lastClosed(e);
      return {
        entryId: e.id,
        uid: e.uid,
        position: e.position,
        name: e.name,
        initials: initialsOf(e.name),
        photoUrl: e.photoUrl,
        category: e.category,
        groupIndex: e.uid ? (groupOf.get(e.uid) ?? null) : null,
        move: last && last.outcome !== 'idle' ? moveOf(last.delta, last.walkover) : null,
        invited: e.status === 'invited',
        isMe: !!filter.uid && e.uid === filter.uid,
        history: historyLines(e),
      };
    });
}

/** A entrada do atleta logado, se ele está no ranking (convidado ainda não tem `uid`). */
export function myEntry(entries: readonly LadderEntry[], uid: string | null): LadderEntry | null {
  if (!uid) return null;
  return entries.find((e) => e.uid === uid && isListed(e)) ?? null;
}

export function listedCount(entries: readonly LadderEntry[]): number {
  return entries.filter(isListed).length;
}

/** Ranking aberto a novatos, em andamento ou para começar, e o atleta ainda fora dele. */
export function canJoinAsNewcomer(ladder: LadderSummary, mine: LadderEntry | null): boolean {
  return ladder.acceptsNewcomers && !mine && (ladder.status === 'draft' || ladder.status === 'running');
}

// ── Datas (sempre no fuso do ranking) ─────────────────────────────────────────

const DAY_MONTH = new Intl.DateTimeFormat('pt-BR', {
  timeZone: LADDER_TIMEZONE,
  weekday: 'short',
  day: '2-digit',
  month: '2-digit',
});

/** `seg., 01/02` → `seg, 01/02` (o ponto da abreviação some, como no app). */
export function formatDayMonth(ms: number): string {
  return DAY_MONTH.format(ms).replace('.', '');
}

/** `YYYY-MM-DD` ao meio-dia UTC: o mesmo dia em qualquer fuso do Brasil. */
function dayKeyMs(key: string): number | null {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(key);
  if (!match) return null;
  return Date.UTC(Number(match[1]), Number(match[2]) - 1, Number(match[3]), 15);
}

/** Linha de situação do ranking, logo abaixo do nome. */
export function ladderHeadline(ladder: LadderSummary, round: LadderRound | null): string {
  if (ladder.status === 'cancelled') return 'Ranking cancelado pelo organizador.';
  if (ladder.status === 'closed') return 'Temporada encerrada. Esta é a classificação final.';
  if (ladder.status === 'draft') {
    const start = dayKeyMs(ladder.firstRoundStartsOn);
    return start !== null ? `A 1ª rodada começa ${formatDayMonth(start)}.` : 'A 1ª rodada ainda não começou.';
  }
  const label = `Rodada ${ladder.currentRound}`;
  if (!round?.startsAtMs || !round.endsAtMs) return `${label} em andamento.`;
  // `endsAt` é o início do dia seguinte ao último dia de jogo.
  return `${label} · de ${formatDayMonth(round.startsAtMs)} a ${formatDayMonth(round.endsAtMs - 1)}.`;
}

// ── Erros da callable ─────────────────────────────────────────────────────────

function errorCode(error: unknown): string {
  const code = (error as { code?: unknown } | null)?.code;
  return typeof code === 'string' ? code.replace(/^functions\//, '') : '';
}

/** Mensagem do `HttpsError`, quando é frase de verdade (e não "NOT FOUND", "internal"). */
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

/** Códigos em que o servidor escreve a frase para o atleta (`joinLadderCore`). */
const SENTENCE_CODES = new Set([
  'invalid-argument',
  'failed-precondition',
  'not-found',
  'permission-denied',
  'already-exists',
]);

export type JoinErrorKind = 'already_member' | 'other';

export function joinErrorKind(error: unknown): JoinErrorKind {
  return errorCode(error) === 'already-exists' ? 'already_member' : 'other';
}

/** Erro de callable ou leitura para a tela: frase pronta, nunca o erro cru. */
export function ladderErrorMessage(error: unknown, fallback: string): string {
  const code = errorCode(error);
  if (code === 'unauthenticated') return 'Sua sessão expirou. Entre de novo para continuar.';
  if (code === 'unavailable' || code === 'deadline-exceeded') {
    return 'Sem conexão com o servidor. Confira sua internet e tente de novo.';
  }
  if (!SENTENCE_CODES.has(code)) return fallback;
  return serverSentence((error as { message?: unknown } | null)?.message) ?? fallback;
}

/** O que muda para quem acabou de entrar: guarda a posição importada ou entra no fim da lista. */
export function joinedMessage(newcomer: boolean): string {
  return newcomer
    ? 'Você entra no fim da lista e ganha um grupo quando a próxima rodada começar.'
    : 'Sua posição na lista está garantida. Os grupos saem quando a 1ª rodada começar.';
}
