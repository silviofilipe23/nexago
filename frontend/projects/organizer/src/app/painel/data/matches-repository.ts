import {
  isKingOfCourtMatchType,
  kocColumnLabel,
  kocPhaseLabel,
  kocRoundStateFrom,
  type KocRoundState,
} from './koc';
import {
  isKingOfBeachMatchType,
  kobPhaseLabel,
  kobPhaseOrder,
  kobRoundLabel,
  kobSlotLabel,
  kobStateFrom,
  type KobMatchState,
} from './kob';
import { collection, doc, getDocs, onSnapshot, query, where, type Unsubscribe } from 'firebase/firestore';
import { courtSidesFromRaw, medicalTimeoutFromRaw, statusOf, technicalTimeoutFromRaw, type CourtSides, type TechnicalTimeout, type MatchDisplayStatus, type MedicalTimeout, servingPlayerSlotFromRaw } from '@nexago/live-scoring';
import { effectiveScoringProfile, scoringProfileFromRaw, setScoreText, type ScoringProfile } from '@nexago/sports';
import { environment } from '../../../environments/environment';
import { organizerFirestore } from './firestore';
import { knockoutPhaseLabel } from './groups-knockout-plan';
import { fetchTeamNames } from './teams-repository';

/** `artifacts/{projectId}/public/data/matches` — mesma coleção que o athlete lê em
 *  `matches-repository.ts`, achatada pro contrato do painel do organizador: `round` vira um
 *  rótulo de fase (a árvore de mata-mata inteira não é reconstruída aqui, só a rotulagem —
 *  ver `bracketColumnHeaderLabel` no athlete pra a versão completa) e `sets`/`resultA`/
 *  `resultB` viram um placar formatado em texto único.
 *
 *  `teamADescription`/`teamBDescription` só existem quando o slot vem de WINNER/LOSER de outro
 *  jogo (`sourceDescription` em `category-bracket-builders.ts`) — partidas de rodada 1 (SEED
 *  direto) só gravam `teamAId`/`teamBId` crus, então o nome precisa vir de `teams` (mesmo join
 *  que `inscriptions-repository.ts` já fazia, ver `teams-repository.ts`). */

/** Status normalizado mora em `@nexago/live-scoring` (a mesa ao vivo do atleta lê o mesmo doc);
 *  reexportado aqui porque metade do painel importa daqui. */
export { statusOf, type MatchDisplayStatus };

/** Placar parcial gravado por `updateLiveMatchScore` (lançamento rápido) — o set em andamento
 *  vive aqui quando a partida NÃO usa a mesa ponto a ponto (que mantém o corrente em `sets[]`).
 *  Mesmo shape lido pelo athlete (`matches-repository.ts` de lá). */
export interface MatchLiveScore {
  setsA: number;
  setsB: number;
  currentGamesA: number;
  currentGamesB: number;
}

/** Id da dupla que deveria ocupar cada lado; `null` no lado que está certo. */
export interface SeedingDrift {
  teamAId: string | null;
  teamBId: string | null;
}

function seedingDriftFrom(raw: unknown): SeedingDrift | null {
  if (!raw || typeof raw !== 'object') return null;
  const data = raw as Record<string, unknown>;
  const teamAId = optionalStr(data['teamAId']);
  const teamBId = optionalStr(data['teamBId']);
  return teamAId || teamBId ? { teamAId, teamBId } : null;
}

export interface TournamentMatch {
  id: string;
  tournamentId: string;
  categoryId: string | null;
  round: string | null; // rótulo da fase/rodada se houver
  team1Label: string;
  team2Label: string;
  score: string | null; // placar formatado (sets) ou null se não jogado
  winnerSide: 1 | 2 | null;
  scheduledAt: Date | null;
  court: string | null;
  status: MatchDisplayStatus;
  /** Campos crus pra operação (placar/agendamento — Tasks O6/O8): ids das duplas (vazio =
   *  slot ainda não decidido), sets numéricos, quadra por id e fim do slot agendado. */
  teamAId: string;
  teamBId: string;
  sets: Array<{ a: number; b: number; tb?: { a: number; b: number } }>;
  /** Perfil de placar carimbado; `null`/ausente em partida antiga (vale a regra histórica). */
  scoringProfile?: ScoringProfile | null;
  /** Partida de games: pontos do game em andamento gravados pela mesa (`null` fora dela). */
  currentGame?: { a: number; b: number } | null;
  courtId: string;
  scheduleEndAt: Date | null;
  /** Dia da JORNADA a que a partida pertence, como o servidor gravou — não é o dia de
   *  calendário de `scheduledAt`: uma grade cheia transborda a meia-noite e a partida
   *  continua sendo do dia anterior. Vazio em doc antigo. Ver `matchBelongsToDay`. */
  dayKey: string;
  /** 1 (set único) ou 3 (MD3) — mesmo parse tolerante do app (`_bestOf`). */
  bestOf: 1 | 3;
  /** Campos crus (Task O6) usados só pra reconstruir a árvore de mata-mata — ver
   *  `bracket-tree.ts`. `matchType` cru ("WB"/"LB"/"Final"/"Third Place"/"knockout"/"group",
   *  case-sensitive como gravado por `category-bracket-builders.ts`), `roundNumber`/
   *  `matchNumber` numéricos, e os ponteiros de avanço (só a dupla eliminação os grava —
   *  eliminatória simples resolve avanço por posição em runtime, sem ponteiro salvo). */
  matchType: string;
  roundNumber: number;
  matchNumber: number;
  winnerAdvanceMatchNumber: number | null;
  /** Slot que o vencedor ocupa na partida destino ('A' | 'B') — define quem fica em cima na
   *  árvore (slot A acima do B), seguindo a fiação da planta (`bracket-definitions`). */
  winnerAdvanceSlot: 'A' | 'B' | null;
  loserAdvanceMatchNumber: number | null;
  /** Campos da operação ao vivo (telão): agregado do lançamento rápido, índice (0-based) do
   *  set corrente mantido pela mesa ponto a ponto dentro de `sets[]` (nulo fora da mesa),
   *  dupla no saque e início real da partida. */
  liveScore: MatchLiveScore | null;
  currentSetIndex: number | null;
  servingTeamId: string;
  /** Posição (1 ou 2) do atleta no saque dentro da dupla de `servingTeamId`; 0 = não declarada.
   *  A posição é a ordem de `player1Id`/`player2Id` do doc de `teams` — é assim que o telão
   *  resolve QUEM está sacando sem nenhum join novo (ver `serving-player.ts`). */
  servingPlayerSlot: number;
  /** Atendimento médico em andamento — o telão mostra quem está sendo atendido e a contagem,
   *  derivada de `startedAt`. Nulo quando ninguém está sendo atendido. */
  medicalTimeout: MedicalTimeout | null;
  /** Tempo técnico em andamento (a mesa grava; o overlay lê). */
  technicalTimeout?: TechnicalTimeout | null;
  /** Lado que a mesa do app está mostrando (a dupla à esquerda/no topo) no set `setIndex` — o
   *  telão de LED espelha a troca de lado do árbitro. Ausente quando nenhuma mesa publicou. */
  courtSides?: CourtSides | null;
  /** Rodada King of the Court, quando `matchType` é `koc_*`. A rodada não tem
   *  dois lados: `teamAId`/`teamBId` vêm vazios e o elenco/estado vivem aqui.
   *  Ausente em toda partida de duelo — opcional de propósito, para que nenhuma
   *  fixture de duelo precise conhecer o formato. Ver `koc.ts`. */
  koc?: KocRoundState | null;
  /** Elenco da partida do Rei/Rainha da Praia (`kob_*`). A partida TEM dois lados, mas
   *  `teamAId`/`teamBId` são chaves sintéticas sem doc em `teams`: quem joga está aqui.
   *  Ausente/`null` em toda outra partida. Ver `kob.ts`. */
  kob?: KobMatchState | null;
  /** Vaga desatualizada: quem a classificação ATUAL dos grupos poria em cada
   *  lado, quando não é quem está lá. O servidor grava (`qualifierDrift`) quando
   *  um placar de grupo é corrigido depois que o mata-mata começou — ver
   *  `seeding-drift.ts`. Ausente em toda partida sem divergência. */
  seedingDrift?: SeedingDrift | null;
  matchStartedAt: Date | null;
  /** Fim real da partida (mesa/lançamento gravam ao completar) — o telão usa pra celebrar
   *  partidas recém-encerradas mesmo quando a TV recarregou no ponto do jogo. */
  matchEndedAt: Date | null;
  /** Encerrada por W.O. (`resultA`/`resultB` = "W.O.") — habilita "Reverter W.O.". Opcional
   *  pra fixture antiga não precisar conhecer o campo. */
  walkover?: boolean;
  /** Partida do qualify (`qualify: true` gravado pelo servidor). Opcional pelo mesmo motivo de
   *  `walkover`: fixture antiga não precisa conhecer o campo. */
  qualify?: boolean;
}

function toDate(v: unknown): Date | null {
  if (v == null) return null;
  if (v instanceof Date) return Number.isNaN(v.getTime()) ? null : v;
  if (typeof v === 'string' || typeof v === 'number') {
    const d = new Date(v);
    return Number.isNaN(d.getTime()) ? null : d;
  }
  const t = v as { toDate?: () => Date; seconds?: number; _seconds?: number };
  if (typeof t.toDate === 'function') {
    const d = t.toDate();
    return d instanceof Date && !Number.isNaN(d.getTime()) ? d : null;
  }
  const seconds = typeof t.seconds === 'number' ? t.seconds : typeof t._seconds === 'number' ? t._seconds : null;
  if (seconds != null) {
    const d = new Date(seconds * 1000);
    return Number.isNaN(d.getTime()) ? null : d;
  }
  return null;
}

function optionalStr(v: unknown): string | null {
  return typeof v === 'string' && v.trim() ? v.trim() : null;
}

interface RawSet {
  a: number;
  b: number;
  tb?: { a: number; b: number };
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

function setsFromRaw(raw: unknown): RawSet[] {
  if (!Array.isArray(raw)) return [];
  return raw
    .map((s) => {
      if (!s || typeof s !== 'object') return null;
      const o = s as Record<string, unknown>;
      const a = typeof o['a'] === 'number' ? o['a'] : null;
      const b = typeof o['b'] === 'number' ? o['b'] : null;
      if (a == null || b == null) return null;
      const tbRaw = o['tb'] as Record<string, unknown> | null | undefined;
      const tb = tbRaw && typeof tbRaw === 'object' && typeof tbRaw['a'] === 'number' && typeof tbRaw['b'] === 'number'
        ? { a: tbRaw['a'], b: tbRaw['b'] }
        : null;
      return tb ? { a, b, tb } : { a, b };
    })
    .filter((s): s is RawSet => s != null);
}

/** Placar em texto ("21-15, 18-21"; games: "6-4, 6-7 (5-7), 10-8"). */
function scoreOf(sets: RawSet[], resultA: string | null, resultB: string | null, profile: ScoringProfile): string | null {
  if (sets.length > 0) return sets.map((s, i) => setScoreText(profile, i, s)).join(', ');
  if (resultA && resultB) {
    const a = resultA.split(',').map((n) => n.trim());
    const b = resultB.split(',').map((n) => n.trim());
    const pairs: string[] = [];
    for (let i = 0; i < Math.max(a.length, b.length); i++) pairs.push(`${a[i] ?? '0'}-${b[i] ?? '0'}`);
    return pairs.join(', ');
  }
  return null;
}

/** Espelha (versão simplificada) `bracketColumnHeaderLabel`/`bracketGroupKey` do athlete —
 *  aqui só o rótulo de texto, sem agrupar partidas em colunas.
 *
 *  ATENÇÃO ao `poolId`: ele significa GRUPO numa partida de duelo, mas numa
 *  rodada King of the Court é a QUADRA da fase (C1, C2…). Sem a saída pelo
 *  formato, a rodada vira "Grupo C1" — e como três telas filtram justamente por
 *  `round` começando em "Grupo " (a aba de grupos, o menu do painel e
 *  `isBracketMatch`), a categoria KOTC inteira aparecia como fase de grupos, com
 *  "A definir × A definir" em todas as linhas, porque a rodada não tem dois
 *  lados. Este é o ponto único que conserta as três. */
function roundLabelOf(
  matchType: string,
  round: number,
  poolId: string,
  koc: KocRoundState | null,
  kob: KobMatchState | null,
  matchNumber: number,
  qualify: boolean,
): string | null {
  if (koc) {
    // `kocRoundLabel` é o índice DENTRO da fase; `matchNumber` é global e só
    // coincide enquanto a primeira fase é a única classificatória.
    return kocPhaseLabel(matchType, koc.roundLabel > 0 ? koc.roundLabel : matchNumber, {
      poolId,
      batteryLabel: koc.batteryLabel,
      bracketsInPhase: koc.bracketsInPhase,
    });
  }
  if (kob) return kobRoundLabel(kob, round);
  if (poolId) return `Grupo ${poolId}`;
  const t = matchType.trim().toLowerCase();
  if (t === 'wb') return `WB · Rodada ${round}`;
  if (t === 'lb') return `LB · Rodada ${round}`;
  if (t === 'final') return 'Final';
  if (t === 'grand final' || t === 'grand_final') return 'Grand Final';
  if (t === 'third place' || t === 'third_place') return '3º Lugar';
  if (qualify) return `Qualify · Rodada ${round}`;
  if (t === 'knockout') return `Rodada ${round}`;
  if (matchType.trim()) return matchType.trim();
  return round > 0 ? `Rodada ${round}` : null;
}

function matchNumberOf(data: Record<string, unknown>): number {
  return typeof data['matchNumber'] === 'number' ? data['matchNumber'] : 0;
}

function advanceMatchNumberOf(raw: unknown): number | null {
  if (!raw || typeof raw !== 'object') return null;
  const n = (raw as Record<string, unknown>)['matchNumber'];
  return typeof n === 'number' ? n : null;
}

function advanceSlotOf(raw: unknown): 'A' | 'B' | null {
  if (!raw || typeof raw !== 'object') return null;
  const slot = (raw as Record<string, unknown>)['teamSlot'];
  if (slot === 'teamAId') return 'A';
  if (slot === 'teamBId') return 'B';
  return null;
}

export interface RawMatch {
  id: string;
  tournamentId: string;
  categoryId: string | null;
  round: string | null;
  teamAId: string | null;
  teamBId: string | null;
  teamADescription: string | null;
  teamBDescription: string | null;
  score: string | null;
  winnerSide: 1 | 2 | null;
  scheduledAt: Date | null;
  court: string | null;
  status: MatchDisplayStatus;
  matchType: string;
  roundNumber: number;
  matchNumber: number;
  winnerAdvanceMatchNumber: number | null;
  winnerAdvanceSlot: 'A' | 'B' | null;
  loserAdvanceMatchNumber: number | null;
  sets: RawSet[];
  courtId: string;
  scheduleEndAt: Date | null;
  dayKey: string;
  bestOf: 1 | 3;
  liveScore: MatchLiveScore | null;
  currentSetIndex: number | null;
  servingTeamId: string;
  servingPlayerSlot: number;
  medicalTimeout: MedicalTimeout | null;
  /** Tempo técnico em andamento (a mesa grava; o overlay lê). */
  technicalTimeout?: TechnicalTimeout | null;
  /** Lado que a mesa do app está mostrando (a dupla à esquerda/no topo) no set `setIndex` — o
   *  telão de LED espelha a troca de lado do árbitro. Ausente quando nenhuma mesa publicou. */
  courtSides?: CourtSides | null;
  koc?: KocRoundState | null;
  kob?: KobMatchState | null;
  seedingDrift?: SeedingDrift | null;
  matchStartedAt: Date | null;
  matchEndedAt: Date | null;
  scoringProfile: ScoringProfile | null;
  currentGame: { a: number; b: number } | null;
  walkover?: boolean;
  qualify: boolean;
}

/** Resultado gravado por `declareMatchWalkover` no lado vencedor. */
const WALKOVER_RESULT = 'W.O.';

/** Exportada para teste: é o ponto onde o documento do Firestore vira linha de
 *  tela, e onde a rodada King of the Court já foi rotulada como grupo. */
export function rawMatchFromDoc(id: string, data: Record<string, unknown>): RawMatch {
  const matchType = optionalStr(data['matchType']) ?? '';
  const poolId = optionalStr(data['poolId']) ?? '';
  const round = typeof data['round'] === 'number' ? data['round'] : 0;
  const sets = setsFromRaw(data['sets']);
  const resultA = optionalStr(data['resultA']);
  const resultB = optionalStr(data['resultB']);
  const koc = isKingOfCourtMatchType(matchType) ? kocRoundStateFrom(data) : null;
  const kob = kobStateFrom(matchType, data);
  const teamAId = optionalStr(data['teamAId']);
  const teamBId = optionalStr(data['teamBId']);
  const winnerId = optionalStr(data['winnerId']);
  const qualify = data['qualify'] === true;
  const winnerSide: 1 | 2 | null = winnerId && teamAId && winnerId === teamAId ? 1 : winnerId && teamBId && winnerId === teamBId ? 2 : null;

  return {
    id,
    tournamentId: optionalStr(data['tournamentId']) ?? '',
    categoryId: optionalStr(data['categoryId']),
    round: roundLabelOf(matchType, round, poolId, koc, kob, matchNumberOf(data), qualify),
    teamAId,
    teamBId,
    teamADescription: optionalStr(data['teamADescription']) ?? kobSlotLabel(kob, 'A'),
    teamBDescription: optionalStr(data['teamBDescription']) ?? kobSlotLabel(kob, 'B'),
    score: scoreOf(sets, resultA, resultB, effectiveScoringProfile(data['scoringProfile'], data['bestOf'] === 1 ? 1 : 3)),
    winnerSide,
    scheduledAt: toDate(data['scheduleTime']),
    court: optionalStr(data['courtName']),
    status: statusOf(data['status']),
    matchType,
    roundNumber: round,
    matchNumber: matchNumberOf(data),
    winnerAdvanceMatchNumber: advanceMatchNumberOf(data['winnerAdvance']),
    winnerAdvanceSlot: advanceSlotOf(data['winnerAdvance']),
    loserAdvanceMatchNumber: advanceMatchNumberOf(data['loserAdvance']),
    sets,
    courtId: optionalStr(data['courtId']) ?? '',
    scheduleEndAt: toDate(data['scheduleEndTime']),
    dayKey: optionalStr(data['dayKey']) ?? '',
    bestOf: data['bestOf'] === 1 ? 1 : 3,
    liveScore: liveScoreFromRaw(data['liveScore']),
    currentSetIndex: intOf(data['currentSetIndex']),
    servingTeamId: optionalStr(data['servingTeamId']) ?? '',
    // Posição no elenco (1–5: individual, dupla, equipe) — a mesa grava até 5 desde a 4b2.
    servingPlayerSlot: servingPlayerSlotFromRaw(data['servingPlayerSlot']),
    medicalTimeout: medicalTimeoutFromRaw(data['medicalTimeout']),
    technicalTimeout: technicalTimeoutFromRaw(data['technicalTimeout']),
    courtSides: courtSidesFromRaw(data['courtSides']),
    koc,
    kob,
    seedingDrift: seedingDriftFrom(data['qualifierDrift']),
    matchStartedAt: toDate(data['matchStartedAt']),
    matchEndedAt: toDate(data['matchEndedAt']),
    scoringProfile: scoringProfileFromRaw(data['scoringProfile']),
    currentGame: gamePointsFromRaw(data['currentGame']),
    walkover: resultA === WALKOVER_RESULT || resultB === WALKOVER_RESULT,
    qualify,
  };
}

function gamePointsFromRaw(raw: unknown): { a: number; b: number } | null {
  if (!raw || typeof raw !== 'object') return null;
  const o = raw as Record<string, unknown>;
  const a = intOf(o['a']);
  const b = intOf(o['b']);
  return a == null || b == null ? null : { a, b };
}

/** Preenche o nome da quadra (`court`) pelo `courtId` quando o jogo não tem `courtName`
 *  gravado. O auto-agendamento (`autoScheduleTournamentDay`) só gravava o `courtId` até o fix
 *  do servidor, então os jogos agendados antes dele apareceriam sem quadra ("—") em jogos,
 *  grupos e placar. Devolve a MESMA lista quando não há nada a resolver, pra não invalidar
 *  computeds à toa. */
export function resolveCourtNames(
  matches: TournamentMatch[],
  courts: readonly { id: string; name: string }[],
): TournamentMatch[] {
  const needsFix = matches.some((m) => !m.court && m.courtId);
  if (!needsFix) return matches;
  const nameById = new Map(courts.map((c) => [c.id, c.name]));
  return matches.map((m) => (m.court || !m.courtId ? m : { ...m, court: nameById.get(m.courtId) || m.courtId }));
}

// ── Colunas de mata-mata (porta fiel de `buildBracketColumns` do athlete) ─────

function isBracketMatch(m: TournamentMatch): boolean {
  return m.matchType.trim().toLowerCase() !== 'group' && !m.round?.startsWith('Grupo ');
}

/** Exportada porque `bracket-tree.ts` reusa a MESMA regra de agrupamento no caminho
 *  legado da árvore de dupla eliminação (chave sem convergência alcançável) — nunca
 *  duplicar esta lógica lá. */
export function bracketGroupKey(m: TournamentMatch): string {
  const t = m.matchType.trim();
  const tLower = t.toLowerCase();
  // KOTC: a fase mora no `round`. Sem ele na chave, um campo com DUAS fases de
  // classificatória colapsaria as duas numa coluna só.
  if (isKingOfCourtMatchType(t)) return `${tLower}:${m.roundNumber}`;
  // Rei/Rainha: a fase mora em `kob.stage`; `round` é a rodada DENTRO do grupo.
  if (isKingOfBeachMatchType(t)) return `${tLower}:${m.kob?.stage ?? 0}`;
  if (tLower === 'wb' || tLower === 'lb') return `${t.toUpperCase()}:${m.roundNumber}`;
  if (tLower === 'knockout') return `knockout:${m.roundNumber}`;
  if (t) return t;
  return `round:${m.roundNumber}`;
}

/** Exportada pelo mesmo motivo de `bracketGroupKey` — ver comentário acima. */
export function bracketGroupSortOrder(m: TournamentMatch): number {
  if (m.kob) return kobPhaseOrder(m.kob);
  const tLower = m.matchType.trim().toLowerCase();
  if (tLower === 'wb') return m.roundNumber * 10;
  if (tLower === 'lb') return m.roundNumber * 10 + 5;
  if (tLower === 'knockout') return 200 + m.roundNumber;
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
  if (base != null) return base * 10 + m.roundNumber;
  return 60 * 10 + m.roundNumber;
}

function bracketColumnHeaderLabel(matches: readonly TournamentMatch[]): string {
  const first = matches[0];
  if (!first) return '';
  const tLower = first.matchType.trim().toLowerCase();
  if (tLower === 'wb') return `WB · Rodada ${first.roundNumber}`;
  if (tLower === 'lb') return `LB · Rodada ${first.roundNumber}`;
  if (tLower === 'final') return 'Final';
  if (tLower === 'grand final' || tLower === 'grand_final') return 'Grand Final';
  if (tLower === 'third place' || tLower === 'third_place') return '3º Lugar';
  if (first.qualify) return `Rodada ${first.roundNumber}`;
  if (tLower === 'knockout') return knockoutPhaseLabel(matches.length);
  // Sem isto a coluna KOTC vira o identificador cru ("koc_round") no cabeçalho.
  if (isKingOfCourtMatchType(first.matchType)) return kocColumnLabel(first.matchType);
  if (first.kob) return kobPhaseLabel(first.kob);
  return first.matchType.trim() || `Rodada ${first.roundNumber}`;
}

export interface BracketColumn {
  key: string;
  label: string;
  matches: TournamentMatch[];
}

/** Agrupa partidas de mata-mata em colunas ordenadas — mesma chave/ordem/rótulo do athlete
 *  (`buildBracketColumns` em `projects/athlete/.../matches-repository.ts`), que espelha o
 *  Flutter. É a fonte de verdade tanto do bracket genérico quanto dos rótulos da árvore DE. */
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

// ── Classificação de grupo (porta fiel de `buildGroupStandings` do athlete) ───

export interface GroupStanding {
  teamId: string;
  teamLabel: string;
  wins: number;
  losses: number;
  setsWon: number;
  setsLost: number;
  gamesWon: number;
  gamesLost: number;
  points: number;
}

interface StandingMutable extends GroupStanding {
  /** Confronto direto contra empatados em vitórias (preenchido depois). */
  h2hWins: number;
  h2hSetDiff: number;
  h2hGameDiff: number;
}

/** Grupo de games: alguma partida do grupo tem perfil efetivo `sets_games`. */
function isGamesGroup(groupMatches: readonly TournamentMatch[]): boolean {
  return groupMatches.some((m) => effectiveScoringProfile(m.scoringProfile, m.bestOf).kind === 'sets_games');
}

export interface GroupStandingColumns {
  made: string;
  madeTitle: string;
  lost: string;
  lostTitle: string;
  diff: string;
  diffTitle: string;
}

/** Rótulos das colunas feitos/tomados/saldo da tabela do grupo: games em grupo de games. */
export function groupStandingColumns(groupMatches: readonly TournamentMatch[]): GroupStandingColumns {
  return isGamesGroup(groupMatches)
    ? { made: 'GF', madeTitle: 'Games feitos', lost: 'GT', lostTitle: 'Games tomados', diff: 'SG', diffTitle: 'Saldo de games (feitos − tomados)' }
    : { made: 'PF', madeTitle: 'Pontos feitos', lost: 'PT', lostTitle: 'Pontos tomados', diff: 'SP', diffTitle: 'Saldo de pontos (feitos − tomados)' };
}

/** Classificação round-robin — mesma cascata de `functions/src/group-standings.ts`:
 *  vitórias → (grupo de games: saldo de sets) → saldo de pontos (game) → confronto direto
 *  (só entre empatados nos critérios anteriores).
 *  Sem seed aqui (a lista do painel não carrega a ordem de entrada do pool).
 *  Só conta partida concluída com vencedor. */
export function buildGroupStandings(groupMatches: readonly TournamentMatch[]): GroupStanding[] {
  const done = groupMatches.filter((m) => m.status === 'completed' && m.winnerSide != null && m.teamAId && m.teamBId);
  const byTeam = new Map<string, StandingMutable>();
  const labelOf = new Map<string, string>();
  for (const m of groupMatches) {
    if (m.teamAId) labelOf.set(m.teamAId, m.team1Label);
    if (m.teamBId) labelOf.set(m.teamBId, m.team2Label);
  }
  const ensure = (id: string): StandingMutable =>
    byTeam.get(id) ??
    byTeam
      .set(id, {
        teamId: id,
        teamLabel: labelOf.get(id) ?? id,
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

  // Garante linha até pra quem ainda não jogou (aparece zerado, como no app).
  for (const m of groupMatches) {
    if (m.teamAId) ensure(m.teamAId);
    if (m.teamBId) ensure(m.teamBId);
  }

  type Played = { winnerId: string; teamAId: string; teamBId: string; setDiff: number; gameDiff: number };
  const played: Played[] = [];

  for (const m of done) {
    const a = ensure(m.teamAId);
    const b = ensure(m.teamBId);
    const winnerId = m.winnerSide === 1 ? m.teamAId : m.teamBId;
    if (m.winnerSide === 1) {
      a.wins++;
      b.losses++;
    } else {
      b.wins++;
      a.losses++;
    }
    let setDiff = 0;
    let gameDiff = 0;
    for (const s of m.sets) {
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
  const games = isGamesGroup(groupMatches);
  const setDiffOf = (id: string): number => {
    const s = byTeam.get(id);
    return games && s ? s.setsWon - s.setsLost : 0;
  };

  // Confronto direto: só jogos entre duplas empatadas em todos os critérios anteriores.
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

function rawToMatch(r: RawMatch, labelOf: (description: string | null, teamId: string | null) => string): TournamentMatch {
  return {
    id: r.id,
    tournamentId: r.tournamentId,
    categoryId: r.categoryId,
    round: r.round,
    team1Label: labelOf(r.teamADescription, r.teamAId),
    team2Label: labelOf(r.teamBDescription, r.teamBId),
    score: r.score,
    winnerSide: r.winnerSide,
    scheduledAt: r.scheduledAt,
    court: r.court,
    status: r.status,
    matchType: r.matchType,
    roundNumber: r.roundNumber,
    matchNumber: r.matchNumber,
    winnerAdvanceMatchNumber: r.winnerAdvanceMatchNumber,
    winnerAdvanceSlot: r.winnerAdvanceSlot,
    loserAdvanceMatchNumber: r.loserAdvanceMatchNumber,
    teamAId: r.teamAId ?? '',
    teamBId: r.teamBId ?? '',
    sets: r.sets,
    courtId: r.courtId,
    scheduleEndAt: r.scheduleEndAt,
    dayKey: r.dayKey,
    bestOf: r.bestOf,
    liveScore: r.liveScore,
    currentSetIndex: r.currentSetIndex,
    servingTeamId: r.servingTeamId,
    servingPlayerSlot: r.servingPlayerSlot,
    medicalTimeout: r.medicalTimeout,
    technicalTimeout: r.technicalTimeout ?? null,
    courtSides: r.courtSides ?? null,
    koc: r.koc,
    kob: r.kob ?? null,
    seedingDrift: r.seedingDrift ?? null,
    matchStartedAt: r.matchStartedAt,
    matchEndedAt: r.matchEndedAt,
    scoringProfile: r.scoringProfile,
    currentGame: r.currentGame,
    walkover: r.walkover ?? false,
    qualify: r.qualify,
  };
}

/** Equipes cujo nome vem de `teams`. As chaves de lado do Rei/Rainha da Praia ficam de fora:
 *  não têm doc lá, e cada uma custaria uma leitura à toa. */
export function teamIdsForNameJoin(rows: readonly RawMatch[]): string[] {
  return rows
    .filter((r) => !r.kob)
    .flatMap((r) => [r.teamAId, r.teamBId])
    .filter((id): id is string => id != null);
}

/** Prioridade igual à do app (`_teamViewModel`): equipe resolvida PRIMEIRO; a descrição
 *  placeholder ("Vencedor Jogo #1", "1º Grupo A") só aparece enquanto o slot não tem equipe
 *  definida — senão a partida seguiria rotulada de placeholder mesmo depois do avanço. */
export function matchesWithTeamNames(rows: readonly RawMatch[], teamNames: ReadonlyMap<string, string>): TournamentMatch[] {
  const labelOf = (description: string | null, teamId: string | null): string => (teamId ? teamNames.get(teamId) : null) ?? description ?? 'A definir';
  return rows.map((r) => rawToMatch(r, labelOf));
}

export async function listMatches(tournamentId: string): Promise<TournamentMatch[]> {
  const db = organizerFirestore();
  const projectId = environment.firebase.projectId;
  if (!projectId) return [];
  const snap = await getDocs(query(collection(db, 'artifacts', projectId, 'public', 'data', 'matches'), where('tournamentId', '==', tournamentId)));
  const rows = snap.docs.map((d) => rawMatchFromDoc(d.id, d.data() as Record<string, unknown>));

  const teamNames = await fetchTeamNames(db, projectId, teamIdsForNameJoin(rows));
  return matchesWithTeamNames(rows, teamNames);
}

/** Histórico de UMA dupla em todos os torneios — duas queries de igualdade (`teamAId`/`teamBId`,
 *  sem `where` de status: não há índice composto), mescladas por id. Quem chama filtra em memória
 *  (encerradas, adversário). Limitação: a identidade da dupla é o `teamId`; uma dupla refeita com
 *  outro id em outro torneio não aparece aqui. */
export async function fetchMatchesOfTeam(teamId: string): Promise<TournamentMatch[]> {
  const projectId = environment.firebase.projectId;
  if (!projectId || !teamId) return [];
  const col = collection(organizerFirestore(), 'artifacts', projectId, 'public', 'data', 'matches');
  const [byA, byB] = await Promise.all([getDocs(query(col, where('teamAId', '==', teamId))), getDocs(query(col, where('teamBId', '==', teamId)))]);
  const byId = new Map<string, TournamentMatch>();
  for (const d of [...byA.docs, ...byB.docs]) {
    byId.set(d.id, rawToMatch(rawMatchFromDoc(d.id, d.data() as Record<string, unknown>), (description) => description ?? 'A definir'));
  }
  return [...byId.values()];
}

/** Versão ao vivo de `listMatches`, SEM o join de nomes — cada snapshot precisa emitir na
 *  hora, e o telão hidrata nomes/fotos por conta própria (`telao-data.service.ts`).
 *  `team1Label`/`team2Label` caem na descrição do slot ("Vencedor Jogo #1") ou "A definir". */
export function watchMatches(
  tournamentId: string,
  onChange: (matches: TournamentMatch[]) => void,
  onError?: (error: unknown) => void,
): Unsubscribe {
  const db = organizerFirestore();
  const projectId = environment.firebase.projectId;
  if (!projectId) {
    onChange([]);
    return () => {};
  }
  return onSnapshot(
    query(collection(db, 'artifacts', projectId, 'public', 'data', 'matches'), where('tournamentId', '==', tournamentId)),
    (snap) => {
      const rows = snap.docs.map((d) => rawMatchFromDoc(d.id, d.data() as Record<string, unknown>));
      onChange(rows.map((r) => rawToMatch(r, (description) => description ?? 'A definir')));
    },
    (err) => onError?.(err),
  );
}

/** UMA partida, por id. O overlay de transmissão fica horas no ar seguindo um jogo só — assinar
 *  a grade inteira do torneio (`watchMatches`) custaria um snapshot a cada ponto de QUALQUER
 *  quadra. Partida apagada/inexistente devolve `null`, e quem mostra decide o que fazer. */
export function watchMatch(
  matchId: string,
  onChange: (match: TournamentMatch | null) => void,
  onError?: (error: unknown) => void,
): Unsubscribe {
  const db = organizerFirestore();
  const projectId = environment.firebase.projectId;
  if (!projectId) {
    onChange(null);
    return () => {};
  }
  return onSnapshot(
    doc(db, 'artifacts', projectId, 'public', 'data', 'matches', matchId),
    (snap) => {
      if (!snap.exists()) {
        onChange(null);
        return;
      }
      const raw = rawMatchFromDoc(snap.id, snap.data() as Record<string, unknown>);
      onChange(rawToMatch(raw, (description) => description ?? 'A definir'));
    },
    (err) => onError?.(err),
  );
}
