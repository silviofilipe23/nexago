import type { VotingPhase, VotingStandings, VotingTally, VotingTallyRow } from '../data/tournament-voting';

/** Dados de teste das telas do Destaque (só os specs importam). */
export function standingFixture(categoryId: string, phase: VotingPhase, extra: Partial<VotingStandings> = {}): VotingStandings {
  return {
    tournamentId: 't1',
    categoryId,
    phase,
    awardLabel: 'Melhor jogador da competição',
    prizeText: 'R$ 200,00 + Medalha',
    candidateCount: 32,
    candidates: [],
    voterCount: null,
    leaders: [],
    othersCount: null,
    othersPct: null,
    winners: [],
    sharedPrize: false,
    finalRows: [],
    athleteVoters: null,
    athleteTotal: null,
    publicVoters: null,
    openedAtMs: null,
    closedAtMs: null,
    announcedAtMs: null,
    ...extra,
  };
}

export function tallyRow(uid: string, name: string, points: number, pct: number, placement = 5, teamLabel = ''): VotingTallyRow {
  return { uid, name, teamLabel, placement, points, athleteVotes: 0, publicVotes: 0, pct };
}

export function tallyFixture(extra: Partial<VotingTally> = {}): VotingTally {
  return {
    rows: [],
    totalPoints: 0,
    athleteVoters: 0,
    athleteTotal: 0,
    publicVoters: 0,
    newAccountVoters: 0,
    winnerUids: [],
    sharedPrize: false,
    closedBy: null,
    closedAtMs: null,
    updatedAtMs: null,
    ...extra,
  };
}
