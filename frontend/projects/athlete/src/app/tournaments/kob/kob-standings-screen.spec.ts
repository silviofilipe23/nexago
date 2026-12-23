import type { KobConfig } from '@nexago/king-of-beach';
import type { TournamentMatch } from '../../data/matches-repository';
import type { KobCategoryPlan } from '../../data/tournaments-repository';
import { kobPhasesOf } from './kob-category';
import type { KobScreenDeps } from './kob-phases-screen';
import { kobStandingsScreenOf, type KobStandingsScreenView } from './kob-standings-screen';
import { kobFinal, kobGroupGames, kobVacancy } from './kob-testing';

const ONE_GROUP: KobConfig = { groupCount: 1, groupSize: 4, qualifiers: 0, pointsPerWin: 3 };
const TWO_GROUPS: KobConfig = { groupCount: 2, groupSize: 4, qualifiers: 4, pointsPerWin: 3 };
const A = ['a1', 'a2', 'a3', 'a4'];
const B = ['b1', 'b2', 'b3', 'b4'];

const DEPS: KobScreenDeps = {
  gender: 'female',
  myAthleteIds: new Set(['a1']),
  athleteNameOf: (id) => id.toUpperCase(),
  athletePlayerOf: (id) => ({ initial: id.charAt(0), photo: null }),
  sideNameOf: () => '',
};

function screenOf(config: KobConfig, matches: readonly TournamentMatch[], plan: Partial<KobCategoryPlan> = {}): KobStandingsScreenView {
  return kobStandingsScreenOf(DEPS, kobPhasesOf({ kob: { config, groups: [], builtStages: [], final: null, ...plan } }, matches)!);
}

function scoresOf(screen: KobStandingsScreenView, id: string): string[] {
  const row = screen.stages.flatMap((stage) => stage.groups).flatMap((group) => group.rows).find((entry) => entry.id === id)!;
  return row.scores.map((score) => `${score.state}:${score.label}`);
}

describe('kobStandingsScreenOf: pontuação por rodada', () => {
  it('mostra os pontos que o lado do atleta fez, com vitória e derrota', () => {
    const screen = screenOf(ONE_GROUP, kobGroupGames({ athletes: A, scores: ['21-15', '18-21'] }));
    // Rodízio de 4: (a1,a4)x(a2,a3), (a1,a2)x(a3,a4), (a1,a3)x(a2,a4).
    expect(scoresOf(screen, 'a1')).toEqual(['won:21', 'lost:18', 'pending:–']);
    expect(scoresOf(screen, 'a3')).toEqual(['lost:15', 'won:21', 'pending:–']);
  });

  it('a soma das rodadas é a coluna de pontos feitos', () => {
    const screen = screenOf(ONE_GROUP, kobGroupGames({ athletes: A, scores: ['21-15', '18-21', '21-9'] }));
    for (const row of screen.stages[0]!.groups[0]!.rows) {
      expect(row.scores.reduce((total, score) => total + Number(score.label), 0)).toBe(row.scored);
    }
  });

  it('diz quem folga na rodada', () => {
    const screen = screenOf({ ...ONE_GROUP, groupSize: 5 }, kobGroupGames({ athletes: [...A, 'a5'] }));
    const states = screen.stages[0]!.groups[0]!.rows.map((row) => row.scores.filter((score) => score.state === 'rest').length);
    expect(states).toEqual([1, 1, 1, 1, 1]);
  });

  it('W.O. sem sets não vira "0"', () => {
    const [first, ...rest] = kobGroupGames({ athletes: A, scores: ['21-15'] });
    const screen = screenOf(ONE_GROUP, [{ ...first!, sets: [] }, ...rest]);
    expect(scoresOf(screen, 'a1')[0]).toBe('won:W.O.');
    expect(scoresOf(screen, 'a2')[0]).toBe('lost:W.O.');
  });

  it('jogo ao vivo mostra o placar do momento sem entrar na tabela', () => {
    const [first, ...rest] = kobGroupGames({ athletes: A });
    const live = { ...first!, status: 'In Progress', sets: [{ a: 7, b: 5 }], currentSetIndex: 0 };
    const screen = screenOf(ONE_GROUP, [live, ...rest]);
    const row = screen.stages[0]!.groups[0]!.rows.find((entry) => entry.id === 'a1')!;
    expect(row.scores[0]!.state).toBe('live');
    expect(row.scores[0]!.label).toBe('7');
    expect([row.played, row.points]).toEqual([0, 0]);
    expect(screen.stages[0]!.hasLive).toBeTrue();
  });
});

describe('kobStandingsScreenOf: geral da fase', () => {
  const bothGroups = [
    ...kobGroupGames({ athletes: A, groupId: 'A', scores: ['21-15', '21-18', '21-10'] }),
    ...kobGroupGames({ athletes: B, groupId: 'B', firstNumber: 4, scores: ['21-19', '21-19', '21-19'] }),
  ];

  it('junta os grupos na ordem da vaga, com a linha de corte', () => {
    const overall = screenOf(TWO_GROUPS, bothGroups).stages[0]!.overall!;
    expect(overall.rows.length).toBe(8);
    expect(overall.rows.slice(0, 2).map((row) => [row.place, row.id, row.groupPlace])).toEqual([
      [1, 'a1', '1ª do Grupo A'],
      [2, 'b1', '1ª do Grupo B'],
    ]);
    expect(overall.rows.map((row) => row.qualifying)).toEqual([true, true, true, true, false, false, false, false]);
    expect(overall.rows.findIndex((row) => row.isCutLine)).toBe(3);
    expect(overall.rows[0]!.pointsPerGame).toBe('3,0');
    expect(overall.rows[0]!.balancePerGame).toBe('+6,7');
  });

  it('some com um grupo só e antes do primeiro resultado', () => {
    expect(screenOf(ONE_GROUP, kobGroupGames({ athletes: A, scores: ['21-15'] })).stages[0]!.overall).toBeNull();
    const undecided = [...kobGroupGames({ athletes: A }), ...kobGroupGames({ athletes: B, groupId: 'B', firstNumber: 4 })];
    expect(screenOf(TWO_GROUPS, undecided).stages[0]!.overall).toBeNull();
  });
});

describe('kobStandingsScreenOf: fase aberta', () => {
  const first = [
    ...kobGroupGames({ athletes: A, groupId: 'A', scores: ['21-15', '21-18', '21-10'] }),
    ...kobGroupGames({ athletes: B, groupId: 'B', firstNumber: 4, scores: ['21-19', '21-19', '21-19'] }),
  ];

  it('abre na última fase montada', () => {
    const vacancy = kobVacancy({ id: 'v1', matchNumber: 7, round: 1, stage: 2, descriptionA: '1º classificado', descriptionB: '2º classificado' });
    const waiting = screenOf(TWO_GROUPS, [...first, vacancy]);
    expect(waiting.currentStage).toBe(1);
    expect(waiting.stages[1]!.emptyText).toBe('A segunda fase é montada quando a classificatória termina, com 4 atletas.');
    const second = kobGroupGames({ athletes: ['a1', 'a2', 'b1', 'b2'], stage: 2, groupId: '2', firstNumber: 7 });
    expect(screenOf(TWO_GROUPS, [...first, ...second]).currentStage).toBe(2);
  });

  it('avisa quando a final já tem elenco: daí em diante a tabela não muda mais', () => {
    const games = kobGroupGames({ athletes: A, scores: ['21-15', '21-18', '21-10'] });
    expect(screenOf(ONE_GROUP, games).isFinalSet).toBeFalse();
    expect(screenOf(ONE_GROUP, [...games, kobFinal({ matchNumber: 4, sideA: ['a1', 'a3'], sideB: ['a2', 'a4'] })]).isFinalSet).toBeTrue();
  });
});
