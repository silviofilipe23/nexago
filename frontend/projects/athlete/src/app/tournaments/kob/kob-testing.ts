import { doublesRotation, kobStateFrom } from '@nexago/king-of-beach';
import type { TournamentMatch } from '../../data/matches-repository';

/**
 * Fixtures de teste do Rei/Rainha da Praia — só os specs importam este arquivo. Os jogos saem do
 * MESMO rodízio que o servidor usa (`doublesRotation`) e passam pela MESMA leitura do documento
 * (`kobStateFrom`), para o teste exercitar o caminho real e não um estado montado à mão.
 */

/** Uma partida do portal com os padrões de "agendada, sem placar". */
export function baseMatch(partial: Partial<TournamentMatch> & Pick<TournamentMatch, 'id'>): TournamentMatch {
  return {
    tournamentId: 't1',
    categoryId: 'c1',
    round: 1,
    matchType: 'quarterfinal',
    poolId: '',
    teamAId: 'A',
    teamBId: 'B',
    teamADescription: null,
    teamBDescription: null,
    status: 'Scheduled',
    resultA: null,
    resultB: null,
    sets: [],
    winnerId: null,
    isGroupMatch: false,
    matchNumber: 1,
    winnerAdvanceMatchNumber: null,
    winnerAdvanceSlot: null,
    scheduleTime: null,
    courtName: null,
    liveScore: null,
    matchStartedAt: null,
    checkIn: { teamA: null, teamB: null },
    queueStatus: null,
    bestOf: 1,
    currentSetIndex: null,
    ...partial,
  };
}

export interface KobGameFixture {
  id: string;
  matchNumber: number;
  round: number;
  stage?: number;
  groupId?: string;
  sideA: readonly string[];
  sideB: readonly string[];
  sitsOut?: readonly string[];
  /** "21-15": encerra a partida com esse placar (vence quem fez mais). */
  score?: string;
  /** Rótulos dos lados; o padrão são os ids juntos por " / ". */
  descriptionA?: string;
  descriptionB?: string;
  categoryId?: string;
}

/** Uma partida de rodada como o Firestore a entrega, já com o estado do formato lido. */
export function kobGame(fixture: KobGameFixture): TournamentMatch {
  const teamAId = `kobside_${fixture.id}_A`;
  const teamBId = `kobside_${fixture.id}_B`;
  const [a, b] = (fixture.score ?? '').split('-').map(Number);
  const isDone = fixture.score != null;
  const matchType = 'kob_round';
  return baseMatch({
    id: fixture.id,
    categoryId: fixture.categoryId ?? 'c1',
    matchNumber: fixture.matchNumber,
    round: fixture.round,
    matchType,
    teamAId,
    teamBId,
    teamADescription: fixture.descriptionA ?? fixture.sideA.join(' / '),
    teamBDescription: fixture.descriptionB ?? fixture.sideB.join(' / '),
    status: isDone ? 'Completed' : 'Scheduled',
    sets: isDone ? [{ a: a ?? 0, b: b ?? 0 }] : [],
    winnerId: isDone ? ((a ?? 0) > (b ?? 0) ? teamAId : teamBId) : null,
    kob: kobStateFrom(matchType, {
      kobStage: fixture.stage ?? 1,
      kobGroupId: fixture.groupId ?? 'A',
      kobSideA: fixture.sideA,
      kobSideB: fixture.sideB,
      kobSitsOut: fixture.sitsOut ?? [],
    }),
  });
}

export interface KobGroupFixture {
  athletes: readonly string[];
  groupId?: string;
  stage?: number;
  /** Número do primeiro jogo; os demais seguem em sequência. */
  firstNumber?: number;
  /** Placar de cada jogo na ordem do rodízio; `null`/ausente = ainda não jogado. */
  scores?: readonly (string | null)[];
  categoryId?: string;
}

/** Todos os jogos do rodízio de um grupo, na ordem de disputa. */
export function kobGroupGames(fixture: KobGroupFixture): TournamentMatch[] {
  const { athletes, groupId = 'A', stage = 1, firstNumber = 1, scores = [] } = fixture;
  const at = (position: number): string => athletes[position] ?? '';
  return doublesRotation(athletes.length).map((game, index) =>
    kobGame({
      id: `s${stage}${groupId}-${index + 1}`,
      matchNumber: firstNumber + index,
      round: game.round,
      stage,
      groupId,
      sideA: game.sideA.map(at),
      sideB: game.sideB.map(at),
      sitsOut: game.sitsOut.map(at),
      score: scores[index] ?? undefined,
      categoryId: fixture.categoryId,
    }),
  );
}

export interface KobVacancyFixture {
  id: string;
  matchNumber: number;
  round: number;
  /** `null` = a final. */
  stage: number | null;
  /** Letra do grupo; o padrão é o grupo único da fase, que leva o número dela. */
  groupId?: string;
  descriptionA: string;
  descriptionB: string;
}

/** Jogo ainda em vaga: sem elenco, só o rótulo de quem vai ocupar cada lado. */
export function kobVacancy(fixture: KobVacancyFixture): TournamentMatch {
  const matchType = fixture.stage === null ? 'kob_final' : 'kob_round';
  return baseMatch({
    id: fixture.id,
    matchNumber: fixture.matchNumber,
    round: fixture.round,
    matchType,
    teamAId: '',
    teamBId: '',
    teamADescription: fixture.descriptionA,
    teamBDescription: fixture.descriptionB,
    kob: kobStateFrom(matchType, { kobStage: fixture.stage, kobGroupId: fixture.groupId ?? (fixture.stage === null ? 'F' : String(fixture.stage)) }),
  });
}

export interface KobFinalFixture {
  id?: string;
  matchNumber: number;
  /** [finalista, parceiro] de cada lado. */
  sideA: readonly [string, string];
  sideB: readonly [string, string];
  score?: string;
}

/** A final com elenco: o primeiro de cada lado é o finalista, o segundo é quem ele escolheu. */
export function kobFinal(fixture: KobFinalFixture): TournamentMatch {
  const id = fixture.id ?? 'final';
  const teamAId = `kobside_${id}_A`;
  const teamBId = `kobside_${id}_B`;
  const [a, b] = (fixture.score ?? '').split('-').map(Number);
  const isDone = fixture.score != null;
  const matchType = 'kob_final';
  return baseMatch({
    id,
    matchNumber: fixture.matchNumber,
    round: 1,
    matchType,
    teamAId,
    teamBId,
    teamADescription: fixture.sideA.join(' / '),
    teamBDescription: fixture.sideB.join(' / '),
    status: isDone ? 'Completed' : 'Scheduled',
    sets: isDone ? [{ a: a ?? 0, b: b ?? 0 }] : [],
    winnerId: isDone ? ((a ?? 0) > (b ?? 0) ? teamAId : teamBId) : null,
    kob: kobStateFrom(matchType, {
      kobStage: null,
      kobSideA: fixture.sideA,
      kobSideB: fixture.sideB,
      kobFinalists: { A: fixture.sideA[0], B: fixture.sideB[0] },
    }),
  });
}
