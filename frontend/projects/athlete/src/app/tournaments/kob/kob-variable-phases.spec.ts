import {
  doublesRotation,
  kobGroupSizes,
  kobSerpentineGroups,
  type KobBuiltStage,
  type KobConfig,
  type KobGroupRoster,
  type KobPhasesView,
} from '@nexago/king-of-beach';
import type { TournamentMatch } from '../../data/matches-repository';
import type { KobCategoryPlan } from '../../data/tournaments-repository';
import { kobPhasesOf, type KobAthleteMatch } from './kob-category';
import { kobPhasesScreenOf, type KobScreenDeps } from './kob-phases-screen';
import { kobFinal, kobGroupGames, kobVacancy } from './kob-testing';

/** Quanto menor o número, mais forte: "s1" vence todos. Pesos irregulares evitam empates. */
const strengthOf = (id: string): number => Math.round(1000 / Number(id.slice(1)));

/** Os jogos de um grupo, todos disputados, com o placar que a força dos atletas dá. */
function playedGroup(stage: number, { id, teamIds }: KobGroupRoster, firstNumber: number): TournamentMatch[] {
  const total = (side: readonly number[]): number => side.reduce((sum, position) => sum + strengthOf(teamIds[position]!), 0);
  const scores = doublesRotation(teamIds.length).map((game) => `${total(game.sideA)}-${total(game.sideB)}`);
  return kobGroupGames({ athletes: teamIds, stage, groupId: id, firstNumber, scores });
}

function playedStage(stage: number, groups: readonly KobGroupRoster[], firstNumber: number): TournamentMatch[] {
  return groups.flatMap((group, i) => playedGroup(stage, group, firstNumber + i * 10));
}

function phasesOf(config: KobConfig, matches: readonly TournamentMatch[], plan: Partial<KobCategoryPlan> = {}): KobPhasesView<KobAthleteMatch> {
  return kobPhasesOf({ kob: { config, groups: [], builtStages: [], final: null, ...plan } }, matches)!;
}

function screenOf(phases: KobPhasesView<KobAthleteMatch>) {
  const deps: KobScreenDeps = {
    gender: 'female',
    myAthleteIds: new Set(),
    athleteNameOf: (id) => id,
    athletePlayerOf: () => ({ initial: 'S', photo: null }),
    sideNameOf: (m, side) => (side === 'A' ? m.teamADescription : m.teamBDescription) ?? '',
  };
  return kobPhasesScreenOf(deps, phases);
}

const qualifyingOf = (phases: KobPhasesView<KobAthleteMatch>, stage: number): string[][] =>
  phases.stages[stage - 1]!.groups.map((group) => group.rows.filter((row) => row.qualifying).map((row) => row.teamId));

describe('Rainha da Praia com 25 atletas: 5 grupos de 5, 2 grupos de 5, 1 grupo de 4 e a final', () => {
  const config: KobConfig = {
    groupCount: 5, groupSize: 5, qualifiers: 10, pointsPerWin: 1,
    stages: [{ groupCount: 2, qualifiers: 4 }, { groupCount: 1, qualifiers: 2 }],
  };
  const groups1 = kobSerpentineGroups(Array.from({ length: 25 }, (_, i) => `s${i + 1}`), kobGroupSizes(25, 5)!);
  const groups2: KobGroupRoster[] = [
    { id: 'A', teamIds: ['s1', 's2', 's3', 's7', 's6'] },
    { id: 'B', teamIds: ['s4', 's5', 's10', 's9', 's8'] },
  ];
  const groups3: KobGroupRoster[] = [{ id: '3', teamIds: ['s1', 's4', 's2', 's5'] }];
  const first = playedStage(1, groups1, 1);
  const second = playedStage(2, groups2, 101);
  const third = playedStage(3, groups3, 201);
  const secondVacancies = ['A', 'B'].map((groupId, i) =>
    kobVacancy({ id: `v2${groupId}`, matchNumber: 101 + i, round: 1, stage: 2, groupId, descriptionA: '2º do Grupo A / 2º do Grupo C', descriptionB: '1º do Grupo E / 2º do Grupo B' }));
  const thirdVacancy = kobVacancy({ id: 'v3', matchNumber: 201, round: 1, stage: 3, descriptionA: '1º classificado / 4º classificado', descriptionB: '2º classificado / 3º classificado' });

  it('antes do sorteio já mostra as três fases, cada uma com o que falta para ela', () => {
    const screen = screenOf(phasesOf(config, []));
    expect(screen.stages.map((stage) => [stage.stage, stage.title, stage.statusLabel, stage.emptyText])).toEqual([
      [1, 'Classificatória', 'A definir', 'Os grupos aparecem assim que o organizador faz o sorteio.'],
      [2, 'Segunda fase', 'A definir', 'A segunda fase é montada quando a classificatória termina, com 10 atletas.'],
      [3, 'Terceira fase', 'A definir', 'A terceira fase é montada quando a segunda fase termina, com 4 atletas.'],
    ]);
  });

  it('a nota de cada fase diz quantas passam e para onde', () => {
    const notes = screenOf(phasesOf(config, first)).stages.map((stage) => stage.note);
    expect(notes[0]).toContain('10 atletas passam para a segunda fase pela colocação no grupo');
    expect(notes[1]).toContain('4 atletas passam para a terceira fase pela colocação no grupo');
    expect(notes[2]).toBe('Todos contra todos em duplas que mudam a cada rodada. As duas melhores fazem a final, cada uma com uma parceira.');
  });

  it('com a segunda fase em vagas, o corte é o da tabela e as vagas saem separadas por grupo', () => {
    const phases = phasesOf(config, [...first, ...secondVacancies, thirdVacancy]);
    expect(phases.stages.map((stage) => stage.cutSize)).toEqual([10, 4, 2]);
    expect(phases.stages[0]!.groups.map((group) => group.cutAfter)).toEqual([2, 2, 2, 2, 2]);
    expect(qualifyingOf(phases, 1).flat().sort()).toEqual(groups2.flatMap((group) => group.teamIds).sort());
    const screen = screenOf(phases);
    expect(screen.stages[1]!.groups).toEqual([]);
    expect(screen.stages[1]!.pendingGroups.map((group) => [group.label, group.games.length])).toEqual([
      ['Grupo A · Jogos a definir', 1],
      ['Grupo B · Jogos a definir', 1],
    ]);
    expect(screen.stages[2]!.pendingGroups.map((group) => group.label)).toEqual(['Jogos a definir']);
  });

  it('a mesma letra em duas fases não mistura as tabelas', () => {
    const phases = phasesOf(config, [...first, ...second, thirdVacancy]);
    const groupA = (stage: number) => phases.stages[stage - 1]!.groups.find((group) => group.groupId === 'A')!;
    expect(groupA(1).rows.map((row) => row.teamId).sort()).toEqual([...groups1[0]!.teamIds].sort());
    expect(groupA(2).rows.map((row) => row.teamId).sort()).toEqual([...groups2[0]!.teamIds].sort());
    expect([groupA(1).total, groupA(2).total]).toEqual([5, 5]);
    expect(groupA(2).rows.find((row) => row.teamId === 's1')?.played).toBe(4);
    expect(screenOf(phases).stages[1]!.groups.map((group) => group.title)).toEqual(['Grupo A', 'Grupo B']);
    expect(qualifyingOf(phases, 2)).toEqual([['s1', 's2'], ['s4', 's5']]);
  });

  it('retrato de outra montagem não vence os jogos: passou quem está na fase', () => {
    const stale: KobBuiltStage = {
      stage: 2,
      qualified: ['s21', 's22', 's23', 's24', 's25', 's16', 's17', 's18', 's19', 's20'],
      groups: [{ id: 'A', teamIds: ['s21', 's22', 's23', 's16', 's17'] }, { id: 'B', teamIds: ['s24', 's25', 's18', 's19', 's20'] }],
    };
    const phases = phasesOf(config, [...first, ...second], { builtStages: [stale] });
    expect(qualifyingOf(phases, 1).flat().sort()).toEqual(groups2.flatMap((group) => group.teamIds).sort());
  });

  it('vai até o pódio, com a 3ª colocada saindo da terceira fase', () => {
    const final = kobFinal({ matchNumber: 301, sideA: ['s1', 's25'], sideB: ['s2', 's24'], score: '21-18' });
    const phases = phasesOf(config, [...first, ...second, ...third, final], { groups: groups1 });
    expect(phases.stages.every((stage) => stage.complete)).toBeTrue();
    expect(qualifyingOf(phases, 3)).toEqual([['s1', 's2']]);
    expect(phases.podium).toEqual({ champion: 's1', championPartner: 's25', runnerUp: 's2', runnerUpPartner: 's24', third: 's4' });
    expect(screenOf(phases).stages[2]!.groups.map((group) => group.title)).toEqual(['Classificação']);
  });
});

describe('última fase com dois grupos: uma finalista de cada', () => {
  const config: KobConfig = { groupCount: 2, groupSize: 8, qualifiers: 8, pointsPerWin: 3, stages: [{ groupCount: 2, qualifiers: 2 }] };
  // O grupo A tem as três mais fortes: sem o corte por colocação, as duas finalistas sairiam dele.
  const decisive: KobGroupRoster[] = [
    { id: 'A', teamIds: ['s1', 's2', 's3', 's16'] },
    { id: 'B', teamIds: ['s4', 's9', 's10', 's11'] },
  ];
  const matches = playedStage(2, decisive, 101);

  it('passa a primeira de cada grupo, com a linha de corte depois dela', () => {
    const phases = phasesOf(config, matches);
    expect(qualifyingOf(phases, 2)).toEqual([['s1'], ['s4']]);
    expect(phases.stages[1]!.groups.map((group) => group.cutAfter)).toEqual([1, 1]);
    expect(screenOf(phases).stages[1]!.note).toContain('As primeiras colocadas dos dois grupos fazem a final, cada uma com uma parceira.');
  });

  it('3º lugar sai dos dois grupos: a melhor segunda colocada, esteja no grupo que estiver', () => {
    const thirdOf = (groups: readonly KobGroupRoster[]): string | null | undefined => {
      const final = kobFinal({ matchNumber: 301, sideA: ['s1', 's16'], sideB: ['s4', 's11'], score: '21-18' });
      return phasesOf(config, [...playedStage(2, groups, 101), final]).podium?.third;
    };
    expect(thirdOf(decisive)).toBe('s2');
    expect(thirdOf([{ ...decisive[1]!, id: 'A' }, { ...decisive[0]!, id: 'B' }])).toBe('s2');
  });
});
