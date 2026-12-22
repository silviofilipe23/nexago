import { doublesRotation } from '@nexago/king-of-beach';
import type { KobBuiltStage, KobGroupRoster } from '../data/kob-category';
import type { TournamentMatch } from '../data/matches-repository';

/** Fixtures dos specs das fases do Rei/Rainha da Praia. Só os specs importam daqui. */

export type KobResult = 'A' | 'B' | [number, number] | 'live' | null;

export const KOB_NAMES: ReadonlyMap<string, string> = new Map([
  ['a1', 'Ana Lima'], ['a2', 'Bela Reis'], ['a3', 'Clara Dias'], ['a4', 'Dora Melo'],
  ['b1', 'Eva Pinto'], ['b2', 'Fábia Cruz'], ['b3', 'Gina Luz'], ['b4', 'Hilda Sá'],
  ['c1', 'Iara Nunes'], ['c2', 'Jô Prado'], ['c3', 'Kátia Vale'], ['c4', 'Lia Mota'],
]);

export function kobGroup(id: string, size = 4): KobGroupRoster {
  return { id, teamIds: Array.from({ length: size }, (_, i) => `${id.toLowerCase()}${i + 1}`) };
}

export function kobMatch(over: Partial<TournamentMatch>): TournamentMatch {
  return {
    id: 'm', tournamentId: 't1', categoryId: 'c1', round: null, team1Label: '', team2Label: '', score: null, winnerSide: null,
    scheduledAt: null, court: null, status: 'scheduled', teamAId: '', teamBId: '', sets: [], courtId: '', scheduleEndAt: null,
    dayKey: '', bestOf: 1, matchType: 'kob_round', roundNumber: 1, matchNumber: 1, matchStartedAt: null, matchEndedAt: null,
    walkover: false, kob: null, ...over,
  } as TournamentMatch;
}

/** 'A'/'B' = W.O. a favor do lado (sem sets); par = placar do set único; 'live' = em andamento. */
function resultFields(result: KobResult): Partial<TournamentMatch> {
  if (result === null) return {};
  if (result === 'live') return { status: 'in_progress', sets: [{ a: 3, b: 2 }] };
  if (typeof result === 'string') return { status: 'completed', winnerSide: result === 'A' ? 1 : 2, walkover: true };
  const [a, b] = result;
  return { status: 'completed', winnerSide: a > b ? 1 : 2, sets: [{ a, b }] };
}

export function kobStageMatches(stage: number, group: KobGroupRoster, results: readonly KobResult[], firstNumber = 1): TournamentMatch[] {
  return doublesRotation(group.teamIds.length).map((game, i) => {
    const pick = (positions: readonly number[]): string[] => positions.map((p) => group.teamIds[p]!);
    const sideA = pick(game.sideA);
    const sideB = pick(game.sideB);
    return kobMatch({
      id: `s${stage}-${group.id}-${i + 1}`,
      roundNumber: game.round,
      matchNumber: firstNumber + i,
      teamAId: sideA.join('+'),
      teamBId: sideB.join('+'),
      ...resultFields(results[i] ?? null),
      kob: { stage, groupId: group.id, sideA, sideB, sitsOut: pick(game.sitsOut), slots: null, finalists: null, isFinal: false, isPlaceholder: false },
    });
  });
}

/** O retrato de uma fase de grupo único, como o servidor grava. */
export function kobBuilt(stage: number, qualified: readonly string[], groups?: KobGroupRoster[]): KobBuiltStage {
  return { stage, qualified: [...qualified], groups: groups ?? [{ id: String(stage), teamIds: [...qualified] }] };
}

/** Vagas de um grupo, antes de a fase ser gerada. */
export function kobSlotMatches(size: number, firstNumber = 50, stage = 2, groupId = String(stage)): TournamentMatch[] {
  return doublesRotation(size).map((game, i) => {
    const label = ([x, y]: readonly [number, number]): [string, string] => [`${x + 1}º classificado`, `${y + 1}º classificado`];
    const slots = { A: label(game.sideA), B: label(game.sideB) };
    return kobMatch({
      id: `s${stage}-${groupId === String(stage) ? '' : `${groupId}-`}${i + 1}`, roundNumber: game.round, matchNumber: firstNumber + i, team1Label: slots.A.join(' / '), team2Label: slots.B.join(' / '),
      kob: { stage, groupId, sideA: [], sideB: [], sitsOut: [], slots, finalists: null, isFinal: false, isPlaceholder: true },
    });
  });
}

export function kobFinalMatch(lineup: { A: [string, string]; B: [string, string] } | null, result: KobResult = null): TournamentMatch {
  return kobMatch({
    id: 'final', matchType: 'kob_final', matchNumber: 99,
    teamAId: lineup?.A.join('+') ?? '', teamBId: lineup?.B.join('+') ?? '',
    ...resultFields(result),
    kob: {
      stage: null, groupId: 'F', sideA: lineup?.A ?? [], sideB: lineup?.B ?? [], sitsOut: [],
      slots: lineup ? null : { A: ['1º da 2ª fase', 'parceiro'], B: ['2º da 2ª fase', 'parceiro'] },
      finalists: lineup ? { A: lineup.A[0], B: lineup.B[0] } : null, isFinal: true, isPlaceholder: !lineup,
    },
  });
}
