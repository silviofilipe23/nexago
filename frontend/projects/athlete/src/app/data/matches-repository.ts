import {
  effectiveScoringProfile,
  gamesPointLabels,
  isSuperTiebreakSet,
  isTiebreakInProgress,
  legacyScoringProfile,
  scoringProfileFromRaw,
  setPointsTarget,
  setScoreText,
  setWinnerSide,
  type ScoringProfile,
} from '@nexago/sports';
import { isKingOfBeachMatchType, kobStateFrom, type KobMatchState } from '@nexago/king-of-beach';
import { collection, doc, getDoc, getDocs, onSnapshot, query, where, type Firestore, type Unsubscribe } from 'firebase/firestore';

/** `artifacts/{projectId}/public/data/matches` — espelha `TournamentMatchMapper` +
 *  `TournamentMatchesLogic` (Flutter).
 *
 *  `winnerAdvance`/`loserAdvance` continuam sendo escritos e LIDOS só pelo Cloud Function
 *  server-side, que preenche a próxima partida quando um resultado é lançado — o client jamais
 *  decide resultado ou avanço por eles. O ponteiro do vencedor é exposto aqui apenas como
 *  informação de DESENHO: `bracket-tree.ts` usa a fiação da planta pra ordenar as colunas e
 *  ligar os conectores da árvore (mesma autoridade visual do painel do organizador). O
 *  agrupamento em colunas (`buildBracketColumns`) segue derivado de `round`+`matchType`+
 *  `matchNumber`, sem depender do ponteiro. */

function toDate(v: unknown): Date | null {
  const t = v as { toDate?: () => Date } | undefined;
  return typeof t?.toDate === 'function' ? t.toDate() : null;
}

function optionalStr(v: unknown): string | null {
  return typeof v === 'string' && v.trim() ? v.trim() : null;
}

export interface MatchSet {
  a: number;
  b: number;
  /** Tie-break do set (partida de games); o super tie-break grava `{a: 1, b: 0, tb}`. */
  tb?: { a: number; b: number };
}

/** Placar parcial gravado por `updateLiveMatchScore` (mesário/staff) — o set em andamento
 *  vive aqui, não em `sets`, que só recebe os sets já fechados. */
export interface MatchLiveScore {
  setsA: number;
  setsB: number;
  currentGamesA: number;
  currentGamesB: number;
}

/** `'present' | 'wo' | ...` — gravado por `callMatchToCourt`/`declareMatchWalkover`. */
export type MatchCheckInStatus = string;

export interface MatchCheckIn {
  teamA: MatchCheckInStatus | null;
  teamB: MatchCheckInStatus | null;
}

export interface TournamentMatch {
  id: string;
  tournamentId: string;
  categoryId: string;
  round: number;
  matchType: string;
  poolId: string;
  teamAId: string;
  teamBId: string;
  teamADescription: string | null;
  teamBDescription: string | null;
  status: string;
  resultA: string | null;
  resultB: string | null;
  sets: MatchSet[];
  winnerId: string | null;
  isGroupMatch: boolean;
  /** Partida do qualify (`qualify: true` gravado pelo servidor). Opcional pra não obrigar os
   *  literais de `TournamentMatch` já existentes; `matchFromDoc` sempre preenche. */
  qualify?: boolean;
  matchNumber: number;
  /** Fiação da planta (`bracket-definitions`): pra qual jogo o VENCEDOR desta partida vai e em
   *  qual slot (A/B). Usado só pelo layout da árvore — ver o cabeçalho deste arquivo. */
  winnerAdvanceMatchNumber: number | null;
  winnerAdvanceSlot: 'A' | 'B' | null;
  scheduleTime: Date | null;
  courtName: string | null;
  /** Id da quadra — decide se a live do YouTube (presa a uma quadra) mostra esta partida.
   *  Opcional: as fábricas de partida dos specs não precisam declarar. */
  courtId?: string | null;
  /** Campos da operação ao vivo (`organizer-match-ops.ts`). */
  liveScore: MatchLiveScore | null;
  matchStartedAt: Date | null;
  checkIn: MatchCheckIn;
  queueStatus: string | null;
  /** Melhor de N sets; ausente em partidas antigas — a UI cai em `DEFAULT_BEST_OF`. */
  bestOf: number | null;
  /** Índice (0-based) do set em andamento — gravado pela MESA ponto a ponto (app I1 / mesa web
   *  do organizador), que mantém o set corrente DENTRO de `sets[]`. Nulo nas partidas lançadas
   *  só pelo placar agregado (`updateLiveMatchScore`/`submitMatchResult`). */
  currentSetIndex: number | null;
  /** Perfil de placar carimbado; ausente/`null` em partida antiga (vale a regra histórica). */
  scoringProfile?: ScoringProfile | null;
  /** Partida de games: pontos do game em andamento gravados pela mesa. */
  currentGame?: { a: number; b: number } | null;
  /** Rei/Rainha da Praia: o elenco de cada lado nesta rodada (`teamAId`/`teamBId` são só uma
   *  chave de lado, sem doc em `teams`). `null` em qualquer outro formato. Opcional pra não
   *  obrigar os literais de `TournamentMatch` já existentes; `matchFromDoc` sempre preenche. */
  kob?: KobMatchState | null;
}

export const DEFAULT_BEST_OF = 3;

function setsFromRaw(raw: unknown): MatchSet[] {
  if (!Array.isArray(raw)) return [];
  return raw
    .map((s) => {
      if (!s || typeof s !== 'object') return null;
      const o = s as Record<string, unknown>;
      const a = typeof o['a'] === 'number' ? o['a'] : null;
      const b = typeof o['b'] === 'number' ? o['b'] : null;
      if (a == null || b == null) return null;
      const tb = gamePointsFromRaw(o['tb']);
      return tb ? { a, b, tb } : { a, b };
    })
    .filter((s): s is MatchSet => s != null);
}

function gamePointsFromRaw(raw: unknown): { a: number; b: number } | null {
  if (!raw || typeof raw !== 'object') return null;
  const o = raw as Record<string, unknown>;
  const a = intOf(o['a']);
  const b = intOf(o['b']);
  return a == null || b == null ? null : { a, b };
}

function intOf(v: unknown): number | null {
  return typeof v === 'number' && Number.isFinite(v) ? Math.trunc(v) : null;
}

function liveScoreFromRaw(raw: unknown): MatchLiveScore | null {
  if (!raw || typeof raw !== 'object') return null;
  const o = raw as Record<string, unknown>;
  const setsA = intOf(o['setsA']);
  const setsB = intOf(o['setsB']);
  const currentGamesA = intOf(o['currentGamesA']);
  const currentGamesB = intOf(o['currentGamesB']);
  if (setsA == null || setsB == null || currentGamesA == null || currentGamesB == null) return null;
  return { setsA, setsB, currentGamesA, currentGamesB };
}

/** `checkIn: { teamA: { status }, teamB: { status } }` — só o `status` interessa ao atleta. */
function checkInFromRaw(raw: unknown): MatchCheckIn {
  const o = raw && typeof raw === 'object' ? (raw as Record<string, unknown>) : {};
  const sideStatus = (side: unknown): string | null => {
    if (!side || typeof side !== 'object') return null;
    return optionalStr((side as Record<string, unknown>)['status']);
  };
  return { teamA: sideStatus(o['teamA']), teamB: sideStatus(o['teamB']) };
}

/** `winnerAdvance: { matchNumber, teamSlot }` — mesmo shape lido pelo painel do organizador. */
function advanceMatchNumberOf(raw: unknown): number | null {
  if (!raw || typeof raw !== 'object') return null;
  return intOf((raw as Record<string, unknown>)['matchNumber']);
}

function advanceSlotOf(raw: unknown): 'A' | 'B' | null {
  if (!raw || typeof raw !== 'object') return null;
  const slot = (raw as Record<string, unknown>)['teamSlot'];
  if (slot === 'teamAId') return 'A';
  if (slot === 'teamBId') return 'B';
  return null;
}

/** Exportada para teste: é onde o doc do Firestore vira partida. */
export function matchFromDoc(id: string, data: Record<string, unknown>): TournamentMatch {
  const matchType = optionalStr(data['matchType']) ?? '';
  return {
    id,
    tournamentId: optionalStr(data['tournamentId']) ?? '',
    categoryId: optionalStr(data['categoryId']) ?? '',
    round: typeof data['round'] === 'number' ? data['round'] : 0,
    matchType,
    poolId: optionalStr(data['poolId']) ?? '',
    teamAId: optionalStr(data['teamAId']) ?? '',
    teamBId: optionalStr(data['teamBId']) ?? '',
    teamADescription: optionalStr(data['teamADescription']),
    teamBDescription: optionalStr(data['teamBDescription']),
    status: optionalStr(data['status']) ?? 'Scheduled',
    resultA: optionalStr(data['resultA']),
    resultB: optionalStr(data['resultB']),
    sets: setsFromRaw(data['sets']),
    winnerId: optionalStr(data['winnerId']),
    isGroupMatch: data['isGroupMatch'] === true,
    qualify: data['qualify'] === true,
    matchNumber: typeof data['matchNumber'] === 'number' ? data['matchNumber'] : 0,
    winnerAdvanceMatchNumber: advanceMatchNumberOf(data['winnerAdvance']),
    winnerAdvanceSlot: advanceSlotOf(data['winnerAdvance']),
    scheduleTime: toDate(data['scheduleTime']),
    courtName: optionalStr(data['courtName']),
    courtId: optionalStr(data['courtId']),
    liveScore: liveScoreFromRaw(data['liveScore']),
    matchStartedAt: toDate(data['matchStartedAt']),
    checkIn: checkInFromRaw(data['checkIn']),
    queueStatus: optionalStr(data['queueStatus']),
    bestOf: intOf(data['bestOf']),
    currentSetIndex: intOf(data['currentSetIndex']),
    scoringProfile: scoringProfileFromRaw(data['scoringProfile']),
    currentGame: gamePointsFromRaw(data['currentGame']),
    kob: kobStateFrom(matchType, data),
  };
}

function matchesCol(db: Firestore, projectId: string) {
  return collection(db, 'artifacts', projectId, 'public', 'data', 'matches');
}

export async function fetchMatchesForCategory(db: Firestore, projectId: string, tournamentId: string, categoryId: string): Promise<TournamentMatch[]> {
  const snap = await getDocs(query(matchesCol(db, projectId), where('tournamentId', '==', tournamentId), where('categoryId', '==', categoryId)));
  return snap.docs.map((d) => matchFromDoc(d.id, d.data() as Record<string, unknown>));
}

export async function fetchMatchesForTournament(db: Firestore, projectId: string, tournamentId: string): Promise<TournamentMatch[]> {
  const snap = await getDocs(query(matchesCol(db, projectId), where('tournamentId', '==', tournamentId)));
  return snap.docs.map((d) => matchFromDoc(d.id, d.data() as Record<string, unknown>));
}

/** Versão ao vivo de `fetchMatchesForTournament`. Só as telas que mostram placar em tempo real
 *  (abas Hoje e Partidas e o detalhe da partida) abrem esse listener — as demais seguem com o
 *  one-shot, pra não pagar a leitura da chave inteira em toda navegação. */
export function watchMatchesForTournament(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  onChange: (matches: TournamentMatch[]) => void,
  onError?: (error: unknown) => void,
): Unsubscribe {
  return onSnapshot(
    query(matchesCol(db, projectId), where('tournamentId', '==', tournamentId)),
    (snap) => onChange(snap.docs.map((d) => matchFromDoc(d.id, d.data() as Record<string, unknown>))),
    (err) => onError?.(err),
  );
}

export async function fetchMatch(db: Firestore, projectId: string, matchId: string): Promise<TournamentMatch | null> {
  const snap = await getDoc(doc(matchesCol(db, projectId), matchId));
  if (!snap.exists()) return null;
  return matchFromDoc(snap.id, snap.data() as Record<string, unknown>);
}

export function matchIsCompleted(m: Pick<TournamentMatch, 'status'>): boolean {
  return m.status.trim().toLowerCase() === 'completed';
}

export function matchIsLive(m: Pick<TournamentMatch, 'status'>): boolean {
  return m.status.trim().toLowerCase() === 'in progress';
}

export function matchIsCanceled(m: Pick<TournamentMatch, 'status'>): boolean {
  return m.status.trim().toLowerCase() === 'canceled';
}

/** Partida ainda por começar. É a janela em que o palpite é aceito — mesma leitura de
 *  `isMatchScheduled` (`functions/src/match-status.ts`), que a callable usa pra travar. */
export function matchIsScheduled(m: Pick<TournamentMatch, 'status'>): boolean {
  return m.status.trim().toLowerCase() === 'scheduled';
}

export function matchBestOf(m: Pick<TournamentMatch, 'bestOf'>): number {
  return m.bestOf && m.bestOf > 0 ? m.bestOf : DEFAULT_BEST_OF;
}

/** Regras de set: moram no núcleo de placar (`@nexago/sports`), o mesmo das functions e do app.
 *  Aqui é a regra histórica (21, decisivo 15 no 3º set de MD3, vantagem 2), que é a de toda
 *  partida sem perfil carimbado. */
export const MIN_ADVANTAGE = 2;

/** Alvo de pontos de um set pelo índice (0-based) dentro do formato — exportado pra quem precisa
 *  montar placares hipotéticos legais (`focus-scenarios.ts`) sem duplicar os números mágicos. */
export function setTargetPointsOf(index: number, bestOf: number): number {
  return setPointsTarget(legacyScoringProfile(bestOf), index);
}

type MatchScoreFields = Pick<
  TournamentMatch,
  'sets' | 'resultA' | 'resultB' | 'liveScore' | 'status' | 'bestOf' | 'currentSetIndex' | 'scoringProfile' | 'currentGame'
>;

/** Perfil efetivo: o carimbo com o nº de sets do doc; sem carimbo, a regra histórica. */
export function matchScoringProfile(m: Pick<TournamentMatch, 'scoringProfile' | 'bestOf'>): ScoringProfile {
  return profileOf(m);
}

function profileOf(m: Pick<TournamentMatch, 'scoringProfile' | 'bestOf'>): ScoringProfile {
  return effectiveScoringProfile(m.scoringProfile, matchBestOf(m));
}

/** Set já decidido pela regra da partida (pontos: 21/15 +2; games: 6 games, tie-break...). */
function setIsWon(sets: readonly MatchSet[], index: number, profile: ScoringProfile): boolean {
  return setWinnerSide(sets, index, profile) !== null;
}

/** Sets ganhos por lado, unificando as três formas em que o placar aparece no doc:
 *  `sets[]` (canônico), `resultA/resultB` (legado, "21,19,10") e `liveScore` (agregado).
 *  Ao vivo, a mesa ponto a ponto mantém o set EM ANDAMENTO dentro de `sets[]` — só sets que
 *  já satisfazem a regra de vitória contam; encerrada, todo set vale (dados históricos podem
 *  fugir da regra e continuam contando como sempre contaram). */
export function matchSetWins(m: MatchScoreFields): [number, number] {
  if (m.sets.length > 0) {
    const profile = profileOf(m);
    const closed = matchIsLive(m) ? m.sets.filter((_, i) => setIsWon(m.sets, i, profile)) : m.sets;
    return [closed.filter((s) => s.a > s.b).length, closed.filter((s) => s.b > s.a).length];
  }
  const legacy = legacySets(m.resultA, m.resultB);
  if (legacy.length > 0) {
    return [legacy.filter((s) => s.a > s.b).length, legacy.filter((s) => s.b > s.a).length];
  }
  return m.liveScore ? [m.liveScore.setsA, m.liveScore.setsB] : [0, 0];
}

/** Sets fechados, já normalizados: usa `sets[]` e cai no formato legado quando ele não existe.
 *  Ao vivo, exclui o set em andamento que a mesa mantém dentro de `sets[]`. */
export function matchClosedSets(m: MatchScoreFields): MatchSet[] {
  const sets = m.sets.length > 0 ? m.sets : legacySets(m.resultA, m.resultB);
  if (!matchIsLive(m)) return sets;
  const profile = profileOf(m);
  return sets.filter((_, i) => setIsWon(sets, i, profile));
}

export interface MatchLiveSetScore {
  /** Número do set pro atleta (1-based, contando só os fechados antes dele). */
  setNumber: number;
  a: number;
  b: number;
  /** Partida de games, vindo da mesa: placar do game em andamento (0/15/30/40/AD, ou os
   *  pontos do tie-break). Ausente em partida de pontos. */
  game?: { a: string; b: string };
  /** Partida de games: o set corrente está num tie-break (normal ou super). */
  tiebreak?: boolean;
  /** Partida de games: o set corrente é o super tie-break — o set fica 0-0 e os pontos correm
   *  em `game`. Ausente fora dele. */
  superTiebreak?: boolean;
}

/** Pontos do set em andamento de uma partida ao vivo, unificando os dois escritores:
 *  a mesa ponto a ponto (app I1 / mesa web do organizador) mantém o set corrente dentro de
 *  `sets[]` + `currentSetIndex`, enquanto o placar agregado (`updateLiveMatchScore`) publica
 *  só `liveScore.currentGames*`. A mesa tem prioridade (é o detalhe real); devolve `null`
 *  fora do ao vivo ou entre sets (corrente ainda sem ponto gravado). */
export function matchLiveCurrentSet(m: MatchScoreFields): MatchLiveSetScore | null {
  if (!matchIsLive(m)) return null;
  if (m.sets.length > 0) {
    const profile = profileOf(m);
    const idx = Math.min(Math.max(m.currentSetIndex ?? m.sets.length - 1, 0), profile.bestOf - 1);
    const s = m.sets[idx];
    if (s && !setIsWon(m.sets, idx, profile)) {
      const score: MatchLiveSetScore = { setNumber: matchClosedSets(m).length + 1, a: s.a, b: s.b };
      if (profile.kind !== 'sets_games') return score;
      const state = { sets: m.sets, currentSetIndex: idx, currentGame: m.currentGame ?? { a: 0, b: 0 }, servingTeamId: '' };
      const live: MatchLiveSetScore = { ...score, game: gamesPointLabels(state, profile), tiebreak: isTiebreakInProgress(state, profile) };
      return isSuperTiebreakSet(profile, idx) ? { ...live, superTiebreak: true } : live;
    }
    // Sem set aberto dentro de sets[] (todos fechados) — o corrente, se houver, está no
    // agregado `liveScore` (fluxo do lançamento rápido: sets fechados + currentGames).
  }
  const live = m.liveScore;
  if (!live) return null;
  const setNumber = m.sets.length > 0 ? matchClosedSets(m).length + 1 : live.setsA + live.setsB + 1;
  return { setNumber, a: live.currentGamesA, b: live.currentGamesB };
}

function legacySets(resultA: string | null, resultB: string | null): MatchSet[] {
  const a = parseLegacyResult(resultA);
  const b = parseLegacyResult(resultB);
  const len = Math.max(a.length, b.length);
  const out: MatchSet[] = [];
  for (let i = 0; i < len; i++) out.push({ a: a[i] ?? 0, b: b[i] ?? 0 });
  return out;
}

/** Partida do Rei/Rainha da Praia. Não é grupo (`poolId` vazio) nem mata-mata: os lados mudam a
 *  cada rodada e a fase vem dos campos `kob*`. Todo recorte "sem grupo = chave" precisa
 *  excluí-la, senão ela vira coluna de mata-mata com o `matchType` cru no título. */
export function isKingOfBeachMatch(m: Pick<TournamentMatch, 'matchType' | 'kob'>): boolean {
  return m.kob != null || isKingOfBeachMatchType(m.matchType);
}

/** Partida de mata-mata (exclui fase de grupos e o Rei/Rainha da Praia) — o mesmo recorte que
 *  `buildBracketColumns` aplica, exposto pra árvore da chave (`bracket-tree.ts`) usar o recorte
 *  idêntico. */
export function isBracketMatch(m: TournamentMatch): boolean {
  if (isKingOfBeachMatch(m)) return false;
  return !m.isGroupMatch && m.matchType.trim().toLowerCase() !== 'group' && m.poolId.trim() === '';
}

/** Exportada porque `bracket-tree.ts` reusa a MESMA regra de agrupamento no caminho
 *  legado da árvore de dupla eliminação (chave sem convergência alcançável) — nunca
 *  duplicar esta lógica lá. */
export function bracketGroupKey(m: TournamentMatch): string {
  const t = m.matchType.trim();
  const tLower = t.toLowerCase();
  if (tLower === 'wb' || tLower === 'lb') return `${t.toUpperCase()}:${m.round}`;
  if (tLower === 'knockout') return `knockout:${m.round}`;
  if (t) return t;
  return `round:${m.round}`;
}

/** Exportada pelo mesmo motivo de `bracketGroupKey` — ver comentário acima. */
export function bracketGroupSortOrder(m: TournamentMatch): number {
  const tLower = m.matchType.trim().toLowerCase();
  if (tLower === 'wb') return m.round * 10;
  if (tLower === 'lb') return m.round * 10 + 5;
  if (tLower === 'knockout') return 200 + m.round;
  if (tLower === 'third place' || tLower === 'third_place') return 8900;
  if (tLower === 'final') return 9000;
  if (tLower === 'grand final' || tLower === 'grand_final') return 9100;
  const named: Record<string, number> = {
    'round of 32': 10,
    'round of 16': 20,
    'quarter-final': 30,
    'quarterfinal': 30,
    'semi-final': 40,
    'semifinal': 40,
    elimination: 50,
    other: 55,
  };
  const base = named[tLower];
  if (base != null) return base * 10 + m.round;
  return 60 * 10 + m.round;
}

function knockoutPhaseLabel(matchCount: number): string {
  if (matchCount >= 16) return '32avos';
  if (matchCount === 8) return 'Oitavas';
  if (matchCount === 4) return 'Quartas';
  if (matchCount === 2) return 'Semifinais';
  return 'Eliminatórias';
}

function bracketColumnHeaderLabel(matches: readonly TournamentMatch[]): string {
  const first = matches[0];
  if (!first) return '';
  if (first.qualify) return `Qualify · Rodada ${first.round}`;
  const tLower = first.matchType.trim().toLowerCase();
  if (tLower === 'wb') return `WB · RODADA ${first.round}`;
  if (tLower === 'lb') return `LB · RODADA ${first.round}`;
  if (tLower === 'final') return 'FINAL';
  if (tLower === 'grand final' || tLower === 'grand_final') return 'GRAND FINAL';
  if (tLower === 'third place' || tLower === 'third_place') return '3º LUGAR';
  if (tLower === 'knockout') return knockoutPhaseLabel(matches.length).toUpperCase();
  return first.matchType.toUpperCase() || `RODADA ${first.round}`;
}

export interface BracketColumn {
  key: string;
  label: string;
  matches: TournamentMatch[];
}

/** Agrupa partidas de mata-mata em colunas ordenadas — espelha
 *  `double_elimination_bracket_layout.dart`/`tournament_matches_logic.dart`, sem a geometria de
 *  conectores (renderiza como colunas simples, não como árvore com linhas). */
export function buildBracketColumns(matches: readonly TournamentMatch[]): BracketColumn[] {
  const bracketMatches = matches.filter(isBracketMatch);
  const byKey = new Map<string, TournamentMatch[]>();
  for (const m of bracketMatches) {
    const key = bracketGroupKey(m);
    (byKey.get(key) ?? byKey.set(key, []).get(key)!).push(m);
  }
  const keys = [...byKey.keys()].sort((a, b) => bracketGroupSortOrder(byKey.get(a)![0]!) - bracketGroupSortOrder(byKey.get(b)![0]!));
  return keys.map((key) => {
    const columnMatches = byKey.get(key)!.sort((a, b) => a.matchNumber - b.matchNumber);
    return { key, label: bracketColumnHeaderLabel(columnMatches), matches: columnMatches };
  });
}

export interface GroupStanding {
  teamId: string;
  wins: number;
  losses: number;
  setsWon: number;
  setsLost: number;
  gamesWon: number;
  gamesLost: number;
  points: number;
}

interface StandingMutable extends GroupStanding {
  h2hWins: number;
  h2hSetDiff: number;
  h2hGameDiff: number;
}

function parseLegacyResult(raw: string | null): number[] {
  if (!raw) return [];
  return raw
    .split(',')
    .map((s) => Number(s.trim()))
    .filter((n) => Number.isFinite(n));
}

/**
 * Classificação de UM grupo. `categoryId` é obrigatório de propósito: `poolId` é único só dentro
 * da categoria — os geradores numeram os grupos como 'A', 'B', 'C'… por categoria (o portal do
 * organizador em `seeds.component.ts` e o app em `category_ops_logic.dart`, ambos
 * `String.fromCharCode(65 + i)`), então TODA categoria de um torneio com fase de grupos tem um
 * "Grupo A". Filtrar só por `poolId` sobre a lista do torneio inteiro (`store.matches()`) fundia
 * o Grupo A da categoria do atleta com o Grupo A das outras: um grupo de 4 duplas aparecia com 8.
 *
 * Cascata (mesma de `functions/src/group-standings.ts`): vitórias → saldo de pontos (game) →
 * confronto direto (só entre empatados em V e SP).
 */
/** Grupo de games: alguma partida do grupo tem perfil efetivo `sets_games`. */
export function isGamesGroup(poolMatches: readonly TournamentMatch[]): boolean {
  return poolMatches.some((m) => profileOf(m).kind === 'sets_games');
}

export function buildGroupStandings(matches: readonly TournamentMatch[], categoryId: string, poolId: string): GroupStanding[] {
  const poolMatches = matches.filter((m) => m.categoryId === categoryId && m.poolId === poolId);
  const byTeam = new Map<string, StandingMutable>();
  const ensure = (id: string) =>
    byTeam.get(id) ??
    byTeam
      .set(id, {
        teamId: id,
        wins: 0,
        losses: 0,
        setsWon: 0,
        setsLost: 0,
        gamesWon: 0,
        gamesLost: 0,
        points: 0,
        h2hWins: 0,
        h2hSetDiff: 0,
        h2hGameDiff: 0,
      })
      .get(id)!;

  // Toda dupla sorteada no grupo tem linha, mesmo zerada: sem isso o grupo aparecia vazio até a
  // primeira partida encerrar e o atleta não conseguia ver com quem ia jogar.
  for (const m of poolMatches) {
    if (m.teamAId) ensure(m.teamAId);
    if (m.teamBId) ensure(m.teamBId);
  }

  type Played = { winnerId: string; teamAId: string; teamBId: string; setDiff: number; gameDiff: number };
  const played: Played[] = [];

  for (const m of poolMatches.filter((m) => matchIsCompleted(m) && m.winnerId && m.teamAId && m.teamBId)) {
    const winnerId = m.winnerId!;
    const a = ensure(m.teamAId);
    const b = ensure(m.teamBId);
    if (winnerId === m.teamAId) {
      a.wins++;
      b.losses++;
    } else if (winnerId === m.teamBId) {
      b.wins++;
      a.losses++;
    }

    const sets = m.sets.length > 0 ? m.sets : parseLegacyResult(m.resultA).map((ga, i) => ({ a: ga, b: parseLegacyResult(m.resultB)[i] ?? 0 }));
    let setDiff = 0;
    let gameDiff = 0;
    for (const s of sets) {
      if (s.a > s.b) {
        a.setsWon++;
        b.setsLost++;
        setDiff++;
      } else if (s.b > s.a) {
        b.setsWon++;
        a.setsLost++;
        setDiff--;
      }
      a.gamesWon += s.a;
      a.gamesLost += s.b;
      b.gamesWon += s.b;
      b.gamesLost += s.a;
      gameDiff += s.a - s.b;
    }
    played.push({ winnerId, teamAId: m.teamAId, teamBId: m.teamBId, setDiff, gameDiff });
  }

  // Grupo de games (spec multiesporte, standings por tipo): saldo de sets antes do saldo de games.
  const games = isGamesGroup(poolMatches);
  const setDiffOf = (id: string): number => {
    const s = byTeam.get(id);
    return games && s ? s.setsWon - s.setsLost : 0;
  };
  const winsOf = (id: string): number => byTeam.get(id)?.wins ?? 0;
  const pointDiffOf = (id: string): number => {
    const s = byTeam.get(id);
    return s ? s.gamesWon - s.gamesLost : 0;
  };
  for (const game of played) {
    if (winsOf(game.teamAId) !== winsOf(game.teamBId)) continue;
    if (setDiffOf(game.teamAId) !== setDiffOf(game.teamBId)) continue;
    if (pointDiffOf(game.teamAId) !== pointDiffOf(game.teamBId)) continue;
    const a = ensure(game.teamAId);
    const b = ensure(game.teamBId);
    if (game.winnerId === game.teamAId) a.h2hWins++;
    else b.h2hWins++;
  }

  const rows = [...byTeam.values()];
  for (const r of rows) r.points = r.wins * 2;
  rows.sort((x, y) => {
    if (y.wins !== x.wins) return y.wins - x.wins;
    const setDiff = setDiffOf(y.teamId) - setDiffOf(x.teamId);
    if (setDiff !== 0) return setDiff;
    const gameDiff = y.gamesWon - y.gamesLost - (x.gamesWon - x.gamesLost);
    if (gameDiff !== 0) return gameDiff;
    return y.h2hWins - x.h2hWins;
  });
  return rows.map(({ h2hWins: _w, h2hSetDiff: _s, h2hGameDiff: _g, ...pub }) => pub);
}

export function distinctPoolIds(matches: readonly TournamentMatch[]): string[] {
  return [...new Set(matches.filter((m) => m.poolId).map((m) => m.poolId))].sort();
}

/** Sets fechados como texto: "21-15", "6-4", "7-6 (7-4)"; o super tie-break mostra os pontos
 *  dele ("10-8"), não o 1×0 gravado. */
export function matchClosedSetTexts(m: Pick<TournamentMatch, 'sets' | 'resultA' | 'resultB' | 'liveScore' | 'status' | 'bestOf' | 'currentSetIndex' | 'scoringProfile' | 'currentGame'>): string[] {
  const profile = profileOf(m);
  return matchClosedSets(m).map((s, i) => setScoreText(profile, i, s));
}

/** Set fechado em números de exibição: o super tie-break entra com os pontos dele. */
export function displaySetScoreOf(m: Pick<TournamentMatch, 'scoringProfile' | 'bestOf'>, index: number, s: MatchSet): { a: number; b: number } {
  const profile = profileOf(m);
  return profile.kind === 'sets_games' && s.tb && isSuperTiebreakSet(profile, index) ? { a: s.tb.a, b: s.tb.b } : { a: s.a, b: s.b };
}

/** Sets fechados em números de exibição (o super tie-break com os pontos dele). */
export function matchClosedDisplaySets(m: Pick<TournamentMatch, 'sets' | 'resultA' | 'resultB' | 'liveScore' | 'status' | 'bestOf' | 'currentSetIndex' | 'scoringProfile' | 'currentGame'>): { a: number; b: number }[] {
  return matchClosedSets(m).map((s, i) => displaySetScoreOf(m, i, s));
}

/** Texto de um set fechado na ótica de um lado ("6-7 (5-7)" visto por B vira "7-6 (7-5)"). */
export function setTextForSide(m: Pick<TournamentMatch, 'scoringProfile' | 'bestOf'>, index: number, s: MatchSet, side: 'A' | 'B'): string {
  const mine: MatchSet = side === 'A' ? s : { a: s.b, b: s.a, ...(s.tb ? { tb: { a: s.tb.b, b: s.tb.a } } : {}) };
  return setScoreText(profileOf(m), index, mine);
}
