/**
 * Painel da rodada do Ranking Escada (spec `2026-12-17-ranking-escada-design.md`, passo 3).
 *
 * Funções puras sobre os docs `ladderRounds/{n}` e `ladderGroups/{round}_{div}_{i}`: situação
 * de cada grupo, resumo da rodada, placar digitado pelo organizador e a classificação prévia.
 *
 * A classificação e o deslocamento repetem o núcleo do servidor
 * (`functions/src/ladder/ladder-standings.ts` e `ladder-groups.ts`) só para mostrar o que vai
 * acontecer no fechamento. Quem decide é o servidor: ao fechar, ele grava `standings`.
 */
import {
  matchWinnerSide,
  normalizeQuickSet,
  quickSetKind,
  validateScoreSets,
  type QuickSetKind,
  type ScoreSet,
  type ScoringProfile,
} from '@nexago/sports';
import { LADDER_TIMEZONE, millisOf } from '@nexago/ladders';
import { addDaysKey } from './escada.model';

export type { LadderRound, RoundStatus } from '@nexago/ladders';
export { LADDER_TIMEZONE, millisOf, parseLadderRound } from '@nexago/ladders';

export type GroupResultStatus = 'none' | 'reported' | 'confirmed' | 'contested';
export type WalkoverReason = 'no_proposal' | 'no_answer' | 'refused_fixed_date' | 'organizer';
export type FixedBy = 'consensus' | 'first' | 'server' | 'organizer';
export type GroupOutcomeKind = 'played' | 'walkover' | 'not_played';

export interface GroupAthlete {
  uid: string;
  name: string;
  photoUrl: string | null;
  category: string;
}

export interface LadderGameView {
  sideA: readonly [string, string];
  sideB: readonly [string, string];
  sitsOut: string | null;
  sets: readonly ScoreSet[];
  interrupted: boolean;
}

export interface LadderProposal {
  id: string;
  by: string;
  startsAtMs: number | null;
  place: string;
  answers: Readonly<Record<string, 'yes' | 'no'>>;
}

export interface GroupStanding {
  uid: string;
  place: number;
  /** Deslocamento em grupos; negativo sobe. */
  delta: number;
  walkover: boolean;
}

export interface LadderGroup {
  id: string;
  round: number;
  divisionId: string;
  /** Grupo 1, 2, 3… */
  index: number;
  /** Na ordem da lista no início da rodada (p1 primeiro). */
  athleteIds: readonly string[];
  athletes: readonly GroupAthlete[];
  responsibleId: string;
  games: readonly LadderGameView[];
  proposals: readonly LadderProposal[];
  fixed: { proposalId: string; by: FixedBy } | null;
  walkovers: Readonly<Record<string, WalkoverReason>>;
  /** Último lembrete de data a quem marca o jogo (automático ou cobrado aqui). */
  schedulerRemindedAtMs: number | null;
  resultStatus: GroupResultStatus;
  reportedBy: string | null;
  reportedAtMs: number | null;
  contestedBy: string | null;
  contestReason: string;
  tiebreak: readonly string[];
  manualOrder: readonly string[] | null;
  status: 'open' | 'closed';
  outcome: GroupOutcomeKind | null;
  standings: readonly GroupStanding[];
  closedWithDispute: boolean;
}

/** Prazo para contestar o placar lançado, igual ao `CONTEST_WINDOW_MS` do servidor. */
export const CONTEST_WINDOW_MS = 24 * 60 * 60 * 1000;

/** Intervalo entre dois lembretes, igual ao `SCHEDULER_REMINDER_COOLDOWN_MS` do servidor. */
export const REMINDER_COOLDOWN_MS = 24 * 60 * 60 * 1000;

// ── Leitura defensiva dos docs ────────────────────────────────────────────────

type Raw = Record<string, unknown>;

function str(raw: unknown): string {
  return typeof raw === 'string' ? raw.trim() : '';
}

function strList(raw: unknown): string[] {
  return Array.isArray(raw) ? raw.filter((x): x is string => typeof x === 'string') : [];
}

function pair(raw: unknown): [string, string] {
  const list = strList(raw);
  return [list[0] ?? '', list[1] ?? ''];
}

function num(raw: unknown, fallback: number): number {
  return typeof raw === 'number' && Number.isFinite(raw) ? raw : fallback;
}

function parseSets(raw: unknown): ScoreSet[] {
  if (!Array.isArray(raw)) return [];
  return raw.map((s) => {
    const set = (s ?? {}) as Raw;
    const tb = set['tb'] as Raw | null | undefined;
    return {
      a: num(set['a'], 0),
      b: num(set['b'], 0),
      tb: tb && typeof tb === 'object' ? { a: num(tb['a'], 0), b: num(tb['b'], 0) } : null,
    };
  });
}

function parseResultStatus(raw: unknown): GroupResultStatus {
  return raw === 'reported' || raw === 'confirmed' || raw === 'contested' ? raw : 'none';
}

function parseOutcome(raw: unknown): GroupOutcomeKind | null {
  return raw === 'played' || raw === 'walkover' || raw === 'not_played' ? raw : null;
}

/** W.O. ficam gravados como lista `[{uid, reason}]`. */
function parseWalkovers(raw: unknown): Record<string, WalkoverReason> {
  if (!Array.isArray(raw)) return {};
  const out: Record<string, WalkoverReason> = {};
  for (const item of raw as Raw[]) {
    const uid = str(item?.['uid']);
    const reason = str(item?.['reason']);
    if (!uid) continue;
    out[uid] = reason === 'no_proposal' || reason === 'no_answer' || reason === 'refused_fixed_date' ? reason : 'organizer';
  }
  return out;
}

function parseAthletes(raw: unknown, ids: readonly string[]): GroupAthlete[] {
  const list = Array.isArray(raw) ? (raw as Raw[]) : [];
  const byUid = new Map(list.map((a) => [str(a?.['uid']), a]));
  return ids.map((uid) => {
    const a = byUid.get(uid) ?? {};
    return {
      uid,
      name: str(a['name']) || 'Atleta',
      photoUrl: str(a['photoUrl']) || null,
      category: str(a['category']),
    };
  });
}

export function parseLadderGroup(id: string, raw: Raw | undefined): LadderGroup {
  const data = raw ?? {};
  const athleteIds = strList(data['athleteIds']);
  const fixedRaw = data['fixed'] as Raw | null | undefined;
  const manual = data['manualOrder'];
  return {
    id,
    round: num(data['round'], 0),
    divisionId: str(data['divisionId']),
    index: num(data['index'], 0),
    athleteIds,
    athletes: parseAthletes(data['athletes'], athleteIds),
    responsibleId: str(data['responsibleId']) || (athleteIds[athleteIds.length - 1] ?? ''),
    games: (Array.isArray(data['games']) ? (data['games'] as Raw[]) : []).map((g) => ({
      sideA: pair(g?.['sideA']),
      sideB: pair(g?.['sideB']),
      sitsOut: str(g?.['sitsOut']) || null,
      sets: parseSets(g?.['sets']),
      interrupted: g?.['interrupted'] === true,
    })),
    proposals: (Array.isArray(data['proposals']) ? (data['proposals'] as Raw[]) : []).map((p) => ({
      id: str(p?.['id']),
      by: str(p?.['by']),
      startsAtMs: millisOf(p?.['startsAt']),
      place: str(p?.['place']),
      answers: (p?.['answers'] && typeof p['answers'] === 'object' ? p['answers'] : {}) as Record<string, 'yes' | 'no'>,
    })),
    fixed:
      fixedRaw && typeof fixedRaw === 'object' && str(fixedRaw['proposalId'])
        ? { proposalId: str(fixedRaw['proposalId']), by: (str(fixedRaw['by']) || 'consensus') as FixedBy }
        : null,
    walkovers: parseWalkovers(data['walkovers']),
    schedulerRemindedAtMs: millisOf(data['schedulerRemindedAt']),
    resultStatus: parseResultStatus(data['resultStatus']),
    reportedBy: str(data['reportedBy']) || null,
    reportedAtMs: millisOf(data['reportedAt']),
    contestedBy: str(data['contestedBy']) || null,
    contestReason: str(data['contestReason']),
    tiebreak: strList(data['tiebreak']),
    manualOrder: Array.isArray(manual) ? strList(manual) : null,
    status: data['status'] === 'closed' ? 'closed' : 'open',
    outcome: parseOutcome(data['outcome']),
    standings: (Array.isArray(data['standings']) ? (data['standings'] as Raw[]) : []).map((s) => ({
      uid: str(s?.['uid']),
      place: num(s?.['place'], 0),
      delta: num(s?.['delta'], 0),
      walkover: s?.['walkover'] === true,
    })),
    closedWithDispute: data['closedWithDispute'] === true,
  };
}

export function sortGroups(groups: readonly LadderGroup[]): LadderGroup[] {
  return [...groups].sort((x, y) => x.divisionId.localeCompare(y.divisionId) || x.index - y.index);
}

// ── Datas e horários (sempre no fuso do ranking) ──────────────────────────────

const DATE_TIME = new Intl.DateTimeFormat('pt-BR', {
  timeZone: LADDER_TIMEZONE,
  weekday: 'short',
  day: '2-digit',
  month: '2-digit',
  hour: '2-digit',
  minute: '2-digit',
  hourCycle: 'h23',
});

/** "sáb, 10/01 às 19:00" no horário de Brasília. */
export function formatDateTime(ms: number | null): string {
  if (ms == null) return '—';
  const parts = DATE_TIME.formatToParts(new Date(ms));
  const get = (type: string) => parts.find((p) => p.type === type)?.value ?? '';
  const weekday = get('weekday').replace('.', '');
  return `${weekday}, ${get('day')}/${get('month')} às ${get('hour')}:${get('minute')}`;
}

export interface RoundDeadlines {
  /** Último dia para o responsável propor data (fim do dia 5). */
  proposalBy: string;
  /** Último dia para todos responderem (fim do dia 7). */
  answerBy: string;
  /** Último dia da rodada. */
  lastDay: string;
}

export function roundDeadlines(startDate: string, durationDays: number): RoundDeadlines {
  return {
    proposalBy: addDaysKey(startDate, 4),
    answerBy: addDaysKey(startDate, 6),
    lastDay: addDaysKey(startDate, durationDays - 1),
  };
}

// ── Situação do grupo ─────────────────────────────────────────────────────────

export type SituationTone = 'green' | 'yellow' | 'red' | 'dim' | 'orange';

export type GroupSituationKey =
  | 'walkover'
  | 'contested'
  | 'reported'
  | 'confirmed'
  | 'scheduled'
  | 'proposed'
  | 'no_proposal'
  | 'closed_played'
  | 'closed_walkover'
  | 'closed_not_played';

export interface GroupSituation {
  key: GroupSituationKey;
  label: string;
  tone: SituationTone;
  /** Precisa do organizador ou ainda não tem placar. */
  pending: boolean;
}

export function hasWalkover(group: LadderGroup): boolean {
  return Object.keys(group.walkovers).length > 0;
}

export function fixedProposalOf(group: LadderGroup): LadderProposal | null {
  if (!group.fixed) return null;
  return group.proposals.find((p) => p.id === group.fixed!.proposalId) ?? null;
}

export function groupSituation(group: LadderGroup): GroupSituation {
  if (group.status === 'closed') {
    if (group.outcome === 'walkover') return { key: 'closed_walkover', label: 'Fechado com W.O.', tone: 'red', pending: false };
    if (group.outcome === 'not_played') return { key: 'closed_not_played', label: 'Não jogado', tone: 'dim', pending: false };
    const label = group.closedWithDispute ? 'Fechado com contestação' : 'Jogado';
    return { key: 'closed_played', label, tone: group.closedWithDispute ? 'yellow' : 'green', pending: false };
  }
  if (hasWalkover(group)) return { key: 'walkover', label: 'W.O.', tone: 'red', pending: false };
  if (group.resultStatus === 'contested') return { key: 'contested', label: 'Placar contestado', tone: 'red', pending: true };
  if (group.resultStatus === 'reported') return { key: 'reported', label: 'Placar lançado', tone: 'yellow', pending: false };
  if (group.resultStatus === 'confirmed') return { key: 'confirmed', label: 'Placar confirmado', tone: 'green', pending: false };
  if (group.fixed) return { key: 'scheduled', label: 'Data marcada', tone: 'orange', pending: true };
  if (group.proposals.length > 0) return { key: 'proposed', label: 'Datas propostas', tone: 'yellow', pending: true };
  return { key: 'no_proposal', label: 'Sem proposta', tone: 'dim', pending: true };
}

export function athleteName(group: LadderGroup, uid: string | null): string {
  if (!uid) return '—';
  return group.athletes.find((a) => a.uid === uid)?.name ?? 'Atleta';
}

/** Linha curta do card do grupo: quem levou W.O., a data marcada ou quantas propostas há.
 *  Com placar lançado, só a data (o placar aparece à parte). */
export function scheduleLine(group: LadderGroup): string {
  const walkovers = Object.entries(group.walkovers);
  if (walkovers.length > 0) {
    return walkovers.map(([uid, reason]) => `W.O. de ${athleteName(group, uid)}: ${WALKOVER_REASON_LABEL[reason]}`).join(' · ');
  }
  const fixed = fixedProposalOf(group);
  if (group.resultStatus !== 'none') return fixed ? `Jogaram ${formatDateTime(fixed.startsAtMs)}` : '';
  if (fixed) return `${formatDateTime(fixed.startsAtMs)}${fixed.place ? ` · ${fixed.place}` : ''}`;
  if (group.proposals.length === 1) return '1 data proposta, sem acordo ainda';
  if (group.proposals.length > 1) return `${group.proposals.length} datas propostas, sem acordo ainda`;
  return `${athleteName(group, group.responsibleId)} ainda não propôs data`;
}

/** `available`: dá para cobrar a data; `cooldown`: já houve lembrete nas últimas 24h;
 *  `none`: não há o que cobrar (tem proposta, placar ou W.O., ou o prazo venceu). */
export type ReminderState = { kind: 'none' | 'available' } | { kind: 'cooldown'; sentAtMs: number };

/** `proposalBy` é o último dia para propor (`roundDeadlines`); `todayKey`, o dia de `nowMs`. */
export function reminderState(group: LadderGroup, proposalBy: string, todayKey: string, nowMs: number): ReminderState {
  if (groupSituation(group).key !== 'no_proposal' || todayKey > proposalBy) return { kind: 'none' };
  const sentAtMs = group.schedulerRemindedAtMs;
  if (sentAtMs == null || nowMs >= sentAtMs + REMINDER_COOLDOWN_MS) return { kind: 'available' };
  return { kind: 'cooldown', sentAtMs };
}

export const WALKOVER_REASON_LABEL: Record<WalkoverReason, string> = {
  no_proposal: 'não propôs data no prazo',
  no_answer: 'não respondeu às datas no prazo',
  refused_fixed_date: 'recusou a data fixada',
  organizer: 'dado pelo organizador',
};

export const FIXED_BY_LABEL: Record<FixedBy, string> = {
  consensus: 'todos aceitaram',
  first: 'fixada pelo 1º do grupo',
  server: 'fixada pelo prazo (mais aceites)',
  organizer: 'fixada pelo organizador',
};

export interface RoundSummary {
  groups: number;
  confirmed: number;
  reported: number;
  contested: number;
  walkover: number;
  scheduled: number;
  unscheduled: number;
}

export function roundSummary(groups: readonly LadderGroup[]): RoundSummary {
  const keys = groups.map((g) => groupSituation(g).key);
  const count = (k: GroupSituationKey) => keys.filter((x) => x === k).length;
  return {
    groups: groups.length,
    confirmed: count('confirmed'),
    reported: count('reported'),
    contested: count('contested'),
    walkover: count('walkover'),
    scheduled: count('scheduled'),
    unscheduled: count('proposed') + count('no_proposal'),
  };
}

export type GroupFilter = 'all' | 'pending' | 'contested' | 'walkover';

export function filterGroups(groups: readonly LadderGroup[], filter: GroupFilter): LadderGroup[] {
  if (filter === 'all') return [...groups];
  return groups.filter((g) => {
    const s = groupSituation(g);
    if (filter === 'pending') return s.pending;
    if (filter === 'contested') return s.key === 'contested';
    return s.key === 'walkover';
  });
}

/** Quantos grupos cada filtro mostra. */
export function filterCounts(groups: readonly LadderGroup[]): Record<GroupFilter, number> {
  const count = (filter: GroupFilter) => filterGroups(groups, filter).length;
  return { all: count('all'), pending: count('pending'), contested: count('contested'), walkover: count('walkover') };
}

/** O que acontece ao fechar a rodada agora, para a confirmação. */
export function closeRoundMessage(groups: readonly LadderGroup[], isFinal: boolean): string {
  const open = groups.filter((g) => g.status === 'open');
  const noResult = open.filter((g) => !hasWalkover(g) && g.resultStatus === 'none').length;
  const contested = open.filter((g) => !hasWalkover(g) && g.resultStatus === 'contested').length;
  const walkover = open.filter(hasWalkover).length;
  const lines: string[] = [];
  if (noResult > 0) lines.push(`${noResult} grupo(s) sem placar ficam como não jogados: todos permanecem no grupo.`);
  if (contested > 0) lines.push(`${contested} contestação(ões) sem resposta: vale o placar lançado.`);
  if (walkover > 0) lines.push(`${walkover} grupo(s) com W.O.: quem levou W.O. desce 2 grupos e os outros ficam.`);
  lines.push(
    isFinal
      ? 'É a última rodada: o ranking encerra e a lista final fica publicada.'
      : 'Na sequência, a lista nova é montada e a próxima rodada é publicada com aviso aos atletas.',
  );
  lines.push('Depois de fechada, a rodada não pode ser reaberta nem ter placar editado.');
  return lines.join(' ');
}

// ── Placar e classificação (espelho do núcleo do servidor) ───────────────────

export function gamesTotal(sets: readonly ScoreSet[]): { a: number; b: number } {
  return sets.reduce((acc, s) => ({ a: acc.a + s.a, b: acc.b + s.b }), { a: 0, b: 0 });
}

/** Interrompido: quem fez mais games; empate não dá vitória. */
export function gameWinner(game: LadderGameView, profile: ScoringProfile): 'A' | 'B' | null {
  if (game.sets.length === 0) return null;
  if (game.interrupted) {
    const { a, b } = gamesTotal(game.sets);
    if (a === b) return null;
    return a > b ? 'A' : 'B';
  }
  return matchWinnerSide(game.sets, profile);
}

export function gameScoreText(game: LadderGameView): string {
  if (game.sets.length === 0) return '—';
  const text = game.sets
    .map((s) => (s.tb ? `${s.a}×${s.b} (${s.tb.a}-${s.tb.b})` : `${s.a}×${s.b}`))
    .join(' · ');
  return game.interrupted ? `${text} (interrompido)` : text;
}

/** Deslocamento por colocação; negativo sobe (`placeDeltas` do servidor). */
export function placeDeltas(groupSize: number): readonly number[] {
  if (groupSize === 4) return [-2, -1, 1, 2];
  if (groupSize === 5) return [-2, -1, 0, 1, 2];
  return Array.from({ length: groupSize }, () => 0);
}

export const WALKOVER_DELTA = 2;

export interface StandingRow {
  uid: string;
  place: number;
  wins: number;
  balance: number;
  delta: number;
  walkover: boolean;
}

export type StandingSource = 'manual' | 'computed' | 'walkover' | 'not_played' | 'final';

export interface StandingsPreview {
  source: StandingSource;
  rows: StandingRow[];
  /** Empatados em vitórias e saldo sem desempate registrado (decide a posição de início). */
  unresolvedTies: string[][];
}

function tally(group: LadderGroup, profile: ScoringProfile): Map<string, { wins: number; balance: number }> {
  const base = new Map(group.athleteIds.map((uid) => [uid, { wins: 0, balance: 0 }]));
  for (const game of group.games) {
    if (game.sets.length === 0) continue;
    const winner = gameWinner(game, profile);
    const { a, b } = gamesTotal(game.sets);
    const credit = (uids: readonly string[], won: boolean, diff: number) => {
      for (const uid of uids) {
        const prev = base.get(uid);
        if (prev) base.set(uid, { wins: prev.wins + (won ? 1 : 0), balance: prev.balance + diff });
      }
    };
    credit(game.sideA, winner === 'A', a - b);
    credit(game.sideB, winner === 'B', b - a);
  }
  return base;
}

function isPermutationOf(candidate: readonly string[] | null, of: readonly string[]): boolean {
  if (!candidate || candidate.length !== of.length) return false;
  const set = new Set(candidate);
  return set.size === of.length && of.every((uid) => set.has(uid));
}

/** Classificação que o fechamento vai aplicar, com a mesma ordem de critérios do servidor:
 *  ordem manual; senão vitórias, saldo, desempate registrado e posição de início. */
export function standingsPreview(group: LadderGroup, profile: ScoringProfile | null): StandingsPreview {
  const ids = group.athleteIds;
  const scores = profile ? tally(group, profile) : new Map<string, { wins: number; balance: number }>();
  const row = (uid: string, i: number, delta: number, walkover = false): StandingRow => ({
    uid,
    place: i + 1,
    wins: scores.get(uid)?.wins ?? 0,
    balance: scores.get(uid)?.balance ?? 0,
    delta,
    walkover,
  });

  if (group.status === 'closed' && group.standings.length > 0) {
    return {
      source: 'final',
      rows: group.standings.map((s) => ({ ...row(s.uid, s.place - 1, s.delta, s.walkover), place: s.place })),
      unresolvedTies: [],
    };
  }
  if (hasWalkover(group)) {
    return {
      source: 'walkover',
      rows: ids.map((uid, i) => row(uid, i, uid in group.walkovers ? WALKOVER_DELTA : 0, uid in group.walkovers)),
      unresolvedTies: [],
    };
  }
  const deltas = placeDeltas(ids.length);
  if (isPermutationOf(group.manualOrder, ids)) {
    return { source: 'manual', rows: group.manualOrder!.map((uid, i) => row(uid, i, deltas[i] ?? 0)), unresolvedTies: [] };
  }
  if (group.resultStatus === 'none') {
    return { source: 'not_played', rows: ids.map((uid, i) => row(uid, i, 0)), unresolvedTies: [] };
  }
  const tbIndex = (uid: string) => {
    const i = group.tiebreak.indexOf(uid);
    return i < 0 ? Number.MAX_SAFE_INTEGER : i;
  };
  const ordered = [...ids].sort((x, y) => {
    const sx = scores.get(x)!;
    const sy = scores.get(y)!;
    return sy.wins - sx.wins || sy.balance - sx.balance || tbIndex(x) - tbIndex(y) || ids.indexOf(x) - ids.indexOf(y);
  });
  const clusters = new Map<string, string[]>();
  for (const uid of ids) {
    const s = scores.get(uid)!;
    const key = `${s.wins}|${s.balance}`;
    clusters.set(key, [...(clusters.get(key) ?? []), uid]);
  }
  const unresolvedTies = [...clusters.values()].filter(
    (uids) => uids.length > 1 && !uids.every((uid) => group.tiebreak.includes(uid)),
  );
  return { source: 'computed', rows: ordered.map((uid, i) => row(uid, i, deltas[i] ?? 0)), unresolvedTies };
}

export function deltaLabel(delta: number): string {
  if (delta < 0) return `▲ ${-delta}`;
  if (delta > 0) return `▼ ${delta}`;
  return '=';
}

export function deltaTone(delta: number): SituationTone {
  if (delta < 0) return 'green';
  if (delta > 0) return 'red';
  return 'dim';
}

// ── Placar digitado pelo organizador ──────────────────────────────────────────

/** Um jogo no formulário: campos em texto para aceitar o campo vazio enquanto digita. */
export interface GameDraft {
  a: string;
  b: string;
  tbA: string;
  tbB: string;
  interrupted: boolean;
}

export function draftFromGame(game: LadderGameView): GameDraft {
  const set = game.sets[0];
  return {
    a: set ? String(set.a) : '',
    b: set ? String(set.b) : '',
    tbA: set?.tb ? String(set.tb.a) : '',
    tbB: set?.tb ? String(set.tb.b) : '',
    interrupted: game.interrupted,
  };
}

function parseScore(raw: string): number | null {
  const t = raw.trim();
  if (!/^\d{1,2}$/.test(t)) return null;
  return Number(t);
}

/** Que campos o jogo mostra: games, games + tie-break ou só o super tie-break. */
export function draftKind(draft: GameDraft, profile: ScoringProfile): QuickSetKind {
  if (draft.interrupted) return 'games';
  const a = parseScore(draft.a) ?? 0;
  const b = parseScore(draft.b) ?? 0;
  return quickSetKind(profile, 0, { a, b, tb: null });
}

export interface ParsedGame {
  sets: ScoreSet[];
  interrupted: boolean;
  error: string | null;
}

/** Jogo pronto para a callable, com a mesma validação do servidor (`validateLadderGame`). */
export function parseGameDraft(draft: GameDraft, profile: ScoringProfile): ParsedGame {
  const kind = draftKind(draft, profile);
  const a = kind === 'super_tiebreak' ? 0 : parseScore(draft.a);
  const b = kind === 'super_tiebreak' ? 0 : parseScore(draft.b);
  if (a == null || b == null) return { sets: [], interrupted: draft.interrupted, error: 'Informe os games das duas duplas.' };

  if (draft.interrupted) {
    const max = profile.kind === 'sets_games' ? profile.gamesPerSet + 1 : 99;
    if (a > max || b > max) return { sets: [], interrupted: true, error: 'Placar parcial fora do intervalo.' };
    return { sets: [{ a, b }], interrupted: true, error: null };
  }

  let tb: { a: number; b: number } | null = null;
  if (kind === 'games_tiebreak' || kind === 'super_tiebreak') {
    const ta = parseScore(draft.tbA);
    const tbb = parseScore(draft.tbB);
    if (ta == null || tbb == null) return { sets: [], interrupted: false, error: 'Informe os pontos do tie-break.' };
    tb = { a: ta, b: tbb };
  }
  const set = normalizeQuickSet(profile, 0, { a, b, tb });
  const issues = validateScoreSets([set], profile);
  // Set único: o "Set 1:" da mensagem compartilhada não acrescenta nada.
  if (issues.length > 0) return { sets: [], interrupted: false, error: issues[0]!.message.replace(/^Set 1: /, '') };
  return { sets: [set], interrupted: false, error: null };
}

/** Jogos como o servidor espera em `setResult`, ou o primeiro erro com o número do jogo. */
export function resultPayload(
  drafts: readonly GameDraft[],
  profile: ScoringProfile,
): { games: { sets: ScoreSet[]; interrupted: boolean }[]; error: string | null } {
  const games: { sets: ScoreSet[]; interrupted: boolean }[] = [];
  for (const [i, d] of drafts.entries()) {
    const parsed = parseGameDraft(d, profile);
    if (parsed.error) return { games: [], error: `Jogo ${i + 1}: ${parsed.error}` };
    games.push({ sets: parsed.sets, interrupted: parsed.interrupted });
  }
  return { games, error: null };
}

/** Os jogos já gravados, para confirmar o placar lançado sem redigitar. */
export function storedResultPayload(group: LadderGroup): { sets: ScoreSet[]; interrupted: boolean }[] {
  return group.games.map((g) => ({
    sets: g.sets.map((s) => (s.tb ? { a: s.a, b: s.b, tb: { a: s.tb.a, b: s.tb.b } } : { a: s.a, b: s.b })),
    interrupted: g.interrupted,
  }));
}

/** Move um atleta na ordem manual (sem mutar a lista). */
export function moveInOrder(order: readonly string[], uid: string, step: -1 | 1): string[] {
  const i = order.indexOf(uid);
  const j = i + step;
  if (i < 0 || j < 0 || j >= order.length) return [...order];
  const next = [...order];
  [next[i], next[j]] = [next[j]!, next[i]!];
  return next;
}
