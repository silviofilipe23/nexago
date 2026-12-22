import { kobGroupGames } from '../tournaments/kob/kob-testing';
import { outcomeOf } from '../tournaments/tournament-live.selectors';
import { collectAthleteMatches } from './athlete-matches';
import { arenaMatchFromDoc, splitAthleteTeams, teamIsSolo, type ArenaMatch, type ArenaTeam } from './teams-repository';

function team(overrides: Partial<ArenaTeam> & Pick<ArenaTeam, 'id'>): ArenaTeam {
  return { player1Id: 'me', player2Id: 'u2', teamName: null, gender: null, teamSize: null, registrationPaid: true, memberUids: [], captainUid: null, tournamentId: null, createdAt: null, ...overrides };
}

const duo = team({ id: 'duo' });
/** O servidor nunca carimba `registrationPaid` na inscrição individual. */
const solo = team({ id: 'solo', player2Id: '', teamSize: 1, memberUids: ['me'], registrationPaid: false });

function duoMatch(id: string): ArenaMatch {
  return arenaMatchFromDoc(id, { matchType: 'group', teamAId: 'duo', teamBId: 'rival', status: 'Completed', winnerId: 'duo' });
}

function kobMatch(id: string): ArenaMatch {
  return arenaMatchFromDoc(id, {
    matchType: 'kob_round',
    status: 'Completed',
    teamAId: `kobside_${id}_A`,
    teamBId: `kobside_${id}_B`,
    winnerId: `kobside_${id}_B`,
    kobStage: 1,
    kobGroupId: 'A',
    kobSideA: ['x', 'y'],
    kobSideB: ['solo', 'z'],
  });
}

describe('splitAthleteTeams', () => {
  it('a inscrição individual não vira equipe listada, mas é achada para buscar jogos', () => {
    const { listed, solo: individual } = splitAthleteTeams([duo, solo]);
    expect(listed.map((t) => t.id)).toEqual(['duo']);
    expect(individual.map((t) => t.id)).toEqual(['solo']);
  });

  it('dupla sem parceiro, dupla não paga e equipe grande não são individuais', () => {
    expect(teamIsSolo(team({ id: 'procura', player2Id: 'me' }))).toBeFalse();
    expect(teamIsSolo(team({ id: 'dupla', registrationPaid: false }))).toBeFalse();
    expect(teamIsSolo(team({ id: 'trio', player2Id: '', teamSize: 3, memberUids: ['me', 'b', 'c'] }))).toBeFalse();
  });
});

describe('collectAthleteMatches', () => {
  it('junta dupla e Rei/Rainha da Praia, cada uma pela própria consulta, e sabe quem venceu', async () => {
    const asked: string[] = [];
    const result = await collectAthleteMatches(
      { listed: [duo], solo: [solo] },
      {
        ofTeam: async (id) => (asked.push(`team:${id}`), [duoMatch('m1')]),
        ofSoloTeam: async (id) => (asked.push(`solo:${id}`), [kobMatch('k1')]),
      },
    );
    expect(asked).toEqual(['team:duo', 'solo:solo']);
    expect(result.teams.map((t) => t.id)).toEqual(['duo']);
    expect(result.matches.map((m) => [m.id, outcomeOf(m, result.myTeamIds)])).toEqual([
      ['m1', 'win'],
      ['k1', 'win'],
    ]);
  });

  it('a mesma partida achada por duas consultas entra uma vez só', async () => {
    const other = team({ id: 'solo-2', player2Id: '', teamSize: 1 });
    const result = await collectAthleteMatches(
      { listed: [duo], solo: [solo, other] },
      { ofTeam: async () => [duoMatch('m1'), duoMatch('m1')], ofSoloTeam: async () => [kobMatch('k1')] },
    );
    expect(result.matches.map((m) => m.id)).toEqual(['m1', 'k1']);
  });

  it('o teto vale para cada grupo e fica com as inscrições individuais mais novas', async () => {
    const older = { ...solo, id: 'antiga', createdAt: new Date(2025, 0, 1) };
    const newer = { ...solo, id: 'nova', createdAt: new Date(2026, 0, 1) };
    const result = await collectAthleteMatches({ listed: [duo, team({ id: 'duo-2' })], solo: [older, newer] }, { ofTeam: async () => [], ofSoloTeam: async () => [] }, 1);
    expect([...result.myTeamIds]).toEqual(['duo', 'nova']);
  });
});

describe('outcomeOf com a chave de lado', () => {
  it('é vitória para os dois atletas do lado e derrota para os outros dois', () => {
    const [game] = kobGroupGames({ athletes: ['a1', 'a2', 'a3', 'a4'], scores: ['21-15'] });
    expect(['a1', 'a4', 'a2', 'a3'].map((id) => outcomeOf(game!, new Set([id])))).toEqual(['win', 'win', 'loss', 'loss']);
    expect(outcomeOf(game!, new Set(['fora']))).toBeNull();
  });
});
