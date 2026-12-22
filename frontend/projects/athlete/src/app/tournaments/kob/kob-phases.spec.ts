import { kobGroupsFromMatches, type KobBuiltStage, type KobConfig } from '@nexago/king-of-beach';
import type { KobCategoryPlan } from '../../data/tournaments-repository';
import { kobAthleteMatchOf, kobPhasesOf, type KobAthleteMatch } from './kob-category';
import { kobFinal, kobGroupGames, kobVacancy } from './kob-testing';

const DIRECT_TO_FINAL: KobConfig = { groupCount: 1, groupSize: 4, qualifiers: 0, pointsPerWin: 3 };
const WITH_SECOND_STAGE: KobConfig = { groupCount: 2, groupSize: 4, qualifiers: 4, pointsPerWin: 3 };
const GROUP_A = ['a1', 'a2', 'a3', 'a4'];
const GROUP_B = ['b1', 'b2', 'b3', 'b4'];

function planOf(config: KobConfig, partial: Partial<KobCategoryPlan> = {}): { kob: KobCategoryPlan } {
  return { kob: { config, groups: [], builtStages: [], final: null, ...partial } };
}

/** O retrato de uma segunda fase de grupo único. */
function secondStageOf(qualified: string[]): KobBuiltStage {
  return { stage: 2, qualified, groups: [{ id: '2', teamIds: qualified }] };
}

/** Rodízio de 4: (1,4)×(2,3), (1,2)×(3,4), (1,3)×(2,4). */
const TWO_GAMES_PLAYED = ['21-15', '21-18'];
const ALL_PLAYED = ['21-15', '21-18', '15-21'];

describe('kobPhasesOf — classificatória', () => {
  it('não é do formato: categoria sem plano não tem fases', () => {
    expect(kobPhasesOf({ kob: null }, [])).toBeNull();
    expect(kobPhasesOf(null, [])).toBeNull();
  });

  it('antes do sorteio a fase existe, vazia', () => {
    const phases = kobPhasesOf(planOf(DIRECT_TO_FINAL), [])!;
    expect(phases.stages.length).toBe(1);
    expect(phases.stages[0]!.groups).toEqual([]);
    expect(phases.final.match).toBeNull();
    expect(phases.podium).toBeNull();
  });

  it('lista todo atleta do grupo na ordem de semeadura antes do primeiro resultado', () => {
    const phases = kobPhasesOf(planOf(DIRECT_TO_FINAL), kobGroupGames({ athletes: GROUP_A }))!;
    const group = phases.stages[0]!.groups[0]!;
    expect(group.rows.map((row) => row.teamId)).toEqual(GROUP_A);
    expect(group.rows.map((row) => row.place)).toEqual([1, 2, 3, 4]);
    expect(group.rows.some((row) => row.qualifying)).toBeFalse();
    expect(group.cutAfter).toBe(2);
    expect([group.done, group.total, group.complete]).toEqual([0, 3, false]);
  });

  it('usa os grupos sorteados do torneio quando eles já chegaram', () => {
    const phases = kobPhasesOf(planOf(DIRECT_TO_FINAL, { groups: [{ id: 'A', teamIds: ['a4', 'a3', 'a2', 'a1'] }] }), [])!;
    expect(phases.stages[0]!.groups[0]?.rows.map((row) => row.teamId)).toEqual(['a4', 'a3', 'a2', 'a1']);
  });

  it('monta a tabela individual: cada atleta soma a vitória e o saldo da dupla da rodada', () => {
    const phases = kobPhasesOf(planOf(DIRECT_TO_FINAL), kobGroupGames({ athletes: GROUP_A, scores: TWO_GAMES_PLAYED }))!;
    const group = phases.stages[0]!.groups[0]!;
    expect(group.rows.map((row) => [row.teamId, row.played, row.wins, row.points, row.balance])).toEqual([
      ['a1', 2, 2, 6, 9],
      ['a4', 2, 1, 3, 3],
      ['a2', 2, 1, 3, -3],
      ['a3', 2, 0, 0, -9],
    ]);
    expect(group.rows.map((row) => row.qualifying)).toEqual([true, true, false, false]);
    expect(group.cutAfter).toBe(2);
    expect([group.done, group.total, group.complete]).toEqual([2, 3, false]);
  });

  it('agrupa os jogos por rodada e diz quem folga', () => {
    const five = ['e1', 'e2', 'e3', 'e4', 'e5'];
    const config: KobConfig = { ...DIRECT_TO_FINAL, groupSize: 5 };
    const group = kobPhasesOf(planOf(config), kobGroupGames({ athletes: five }))!.stages[0]!.groups[0]!;
    expect(group.rounds.length).toBe(5);
    expect(group.rounds[0]?.sitsOut).toEqual(['e1']);
    expect(group.rounds[0]?.matches.length).toBe(1);
    expect(group.rounds.map((round) => round.round)).toEqual([1, 2, 3, 4, 5]);
  });

  it('W.O. sem sets vale a vitória e não mexe no saldo', () => {
    const games = kobGroupGames({ athletes: GROUP_A });
    const walkover = { ...games[0]!, status: 'Completed', winnerId: games[0]!.teamAId };
    const group = kobPhasesOf(planOf(DIRECT_TO_FINAL), [walkover, ...games.slice(1)])!.stages[0]!.groups[0]!;
    const winner = group.rows.find((row) => row.teamId === 'a1')!;
    expect([winner.wins, winner.points, winner.balance]).toEqual([1, 3, 0]);
  });

  it('lê os grupos dos jogos quando o torneio em memória ainda não os tem', () => {
    const matches = [...kobGroupGames({ athletes: GROUP_B, groupId: 'B', firstNumber: 4 }), ...kobGroupGames({ athletes: GROUP_A })];
    const groups = kobGroupsFromMatches(matches.map(kobAthleteMatchOf).filter((m): m is KobAthleteMatch => m !== null));
    expect(groups).toEqual([
      { id: 'A', teamIds: GROUP_A },
      { id: 'B', teamIds: GROUP_B },
    ]);
  });
});

describe('kobPhasesOf — segunda fase', () => {
  const stage1 = [
    ...kobGroupGames({ athletes: GROUP_A, scores: ALL_PLAYED }),
    ...kobGroupGames({ athletes: GROUP_B, groupId: 'B', firstNumber: 4, scores: ALL_PLAYED }),
  ];
  const vacancies = [
    kobVacancy({ id: 'v1', matchNumber: 7, round: 1, stage: 2, descriptionA: '1º classificado / 4º classificado', descriptionB: '2º classificado / 3º classificado' }),
    kobVacancy({ id: 'v2', matchNumber: 8, round: 2, stage: 2, descriptionA: '1º classificado / 2º classificado', descriptionB: '3º classificado / 4º classificado' }),
  ];

  it('enquanto é vaga, ninguém está confirmado nela: mostra as vagas e o corte de agora', () => {
    const phases = kobPhasesOf(planOf(WITH_SECOND_STAGE, { builtStages: [secondStageOf(['a3', 'b3', 'a2', 'b2'])] }), [...stage1, ...vacancies])!;
    expect(phases.stages.map((stage) => stage.stage)).toEqual([1, 2]);
    expect(phases.stages[1]?.groups).toEqual([]);
    expect(phases.stages[1]?.pending.map((m) => m.match.id)).toEqual(['v1', 'v2']);
    // O retrato do torneio (lido uma vez) NÃO vence as partidas ao vivo: com jogo em vaga, o
    // corte é o da tabela — a4 e a1 pelo grupo A, nunca o a3 do retrato velho.
    const groupA = phases.stages[0]!.groups.find((group) => group.groupId === 'A')!;
    expect(groupA.rows.filter((row) => row.qualifying).map((row) => row.teamId)).toEqual(['a4', 'a1']);
    expect(groupA.complete).toBeTrue();
  });

  it('sem jogo da segunda fase carregado, vale o retrato do torneio', () => {
    const phases = kobPhasesOf(planOf(WITH_SECOND_STAGE, { builtStages: [secondStageOf(['a1', 'b1', 'a2', 'b2'])] }), stage1)!;
    const groupA = phases.stages[0]!.groups.find((group) => group.groupId === 'A')!;
    // Quem passou sobe na ordem — o empate que o organizador decidiu aparece como ele decidiu.
    expect(groupA.rows.map((row) => row.teamId)).toEqual(['a1', 'a2', 'a4', 'a3']);
    expect(groupA.rows.map((row) => row.qualifying)).toEqual([true, true, false, false]);
    expect(phases.stages[1]?.groups[0]?.rows.map((row) => row.teamId)).toEqual(['a1', 'b1', 'a2', 'b2']);
  });

  it('quem passou empatado em tudo aparece na ordem que o organizador decidiu', () => {
    const tied = [...kobGroupGames({ athletes: GROUP_A }), ...kobGroupGames({ athletes: GROUP_B, groupId: 'B', firstNumber: 4 })];
    const phases = kobPhasesOf(planOf(WITH_SECOND_STAGE, { builtStages: [secondStageOf(['a3', 'b1', 'a2', 'b2'])] }), tied)!;
    const groupA = phases.stages[0]!.groups.find((group) => group.groupId === 'A')!;
    expect(groupA.rows.map((row) => row.teamId)).toEqual(['a3', 'a2', 'a1', 'a4']);
  });

  it('com elenco, a segunda fase é um grupo só e marca quem classificou na primeira', () => {
    const stage2 = kobGroupGames({ athletes: ['a4', 'b4', 'a1', 'b1'], stage: 2, groupId: '2', firstNumber: 7, scores: ['21-10'] });
    const phases = kobPhasesOf(planOf(WITH_SECOND_STAGE), [...stage1, ...stage2])!;
    expect(phases.stages[1]?.groups.length).toBe(1);
    expect(phases.stages[1]?.groups[0]?.rows.map((row) => row.teamId).sort()).toEqual(['a1', 'a4', 'b1', 'b4']);
    expect(phases.stages[1]?.pending).toEqual([]);
    expect([phases.stages[1]?.done, phases.stages[1]?.total, phases.stages[1]?.complete]).toEqual([1, 3, false]);
    const groupB = phases.stages[0]!.groups.find((group) => group.groupId === 'B')!;
    expect(groupB.rows.filter((row) => row.qualifying).map((row) => row.teamId).sort()).toEqual(['b1', 'b4']);
  });
});

describe('kobPhasesOf — final e pódio', () => {
  const stage1 = kobGroupGames({ athletes: GROUP_A, scores: ALL_PLAYED });

  it('final em vaga não tem finalistas nem pódio', () => {
    const vacancy = kobVacancy({ id: 'f', matchNumber: 4, round: 1, stage: null, descriptionA: '1º classificado / parceiro', descriptionB: '2º classificado / parceiro' });
    const phases = kobPhasesOf(planOf(DIRECT_TO_FINAL), [...stage1, vacancy])!;
    expect(phases.final.match?.match.id).toBe('f');
    expect(phases.final.finalists).toBeNull();
    expect(phases.podium).toBeNull();
  });

  it('final montada mostra os finalistas e os parceiros, ainda sem pódio', () => {
    const phases = kobPhasesOf(planOf(DIRECT_TO_FINAL), [...stage1, kobFinal({ matchNumber: 4, sideA: ['a4', 'a3'], sideB: ['a1', 'a2'] })])!;
    expect(phases.final.finalists).toEqual(['a4', 'a1']);
    expect(phases.final.partners).toEqual(['a3', 'a2']);
    expect(phases.podium).toBeNull();
  });

  it('o título é do finalista do lado vencedor, nunca do parceiro', () => {
    const final = kobFinal({ matchNumber: 4, sideA: ['a4', 'a3'], sideB: ['a1', 'a2'], score: '18-21' });
    const podium = kobPhasesOf(planOf(DIRECT_TO_FINAL), [...stage1, final])!.podium!;
    expect(podium.champion).toBe('a1');
    expect(podium.championPartner).toBe('a2');
    expect(podium.runnerUp).toBe('a4');
    expect(podium.runnerUpPartner).toBe('a3');
  });

  it('3º lugar: o gravado na final vence; sem ele, o melhor da fase decisiva que não é finalista', () => {
    const final = kobFinal({ matchNumber: 4, sideA: ['a4', 'a3'], sideB: ['a1', 'a2'], score: '21-18' });
    expect(kobPhasesOf(planOf(DIRECT_TO_FINAL), [...stage1, final])!.podium?.third).toBe('a2');
    const recorded = planOf(DIRECT_TO_FINAL, { final: { finalists: ['a4', 'a1'], partners: ['a3', 'a2'], third: 'a3' } });
    expect(kobPhasesOf(recorded, [...stage1, final])!.podium?.third).toBe('a3');
  });
});
