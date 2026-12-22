import type { KobConfig } from '@nexago/king-of-beach';
import type { TournamentMatch } from '../../data/matches-repository';
import type { KobCategoryPlan } from '../../data/tournaments-repository';
import { kobPhasesOf } from './kob-category';
import { kobPhasesScreenOf, type KobScreenDeps } from './kob-phases-screen';
import { kobFinal, kobGroupGames, kobVacancy } from './kob-testing';

const DIRECT_TO_FINAL: KobConfig = { groupCount: 1, groupSize: 4, qualifiers: 0, pointsPerWin: 3 };
const WITH_SECOND_STAGE: KobConfig = { groupCount: 2, groupSize: 4, qualifiers: 4, pointsPerWin: 3 };
const NAMES: Record<string, string> = { a1: 'Ana', a2: 'Bia', a3: 'Cida', a4: 'Duda', e1: 'Eva' };

function depsOf(partial: Partial<KobScreenDeps> = {}): KobScreenDeps {
  return {
    gender: 'female',
    myAthleteIds: new Set(['a1']),
    athleteNameOf: (id) => NAMES[id] ?? id,
    athletePlayerOf: (id) => ({ initial: (NAMES[id] ?? id).charAt(0), photo: null }),
    sideNameOf: (m, side) => (side === 'A' ? m.teamADescription : m.teamBDescription) ?? '',
    ...partial,
  };
}

function screenOf(config: KobConfig, matches: readonly TournamentMatch[], deps = depsOf(), plan: Partial<KobCategoryPlan> = {}) {
  const phases = kobPhasesOf({ kob: { config, groups: [], builtStages: [], final: null, ...plan } }, matches)!;
  return kobPhasesScreenOf(deps, phases);
}

describe('kobPhasesScreenOf — tabela individual', () => {
  const screen = screenOf(DIRECT_TO_FINAL, kobGroupGames({ athletes: ['a1', 'a2', 'a3', 'a4'], scores: ['21-15', '21-18'] }));
  const group = screen.stages[0]!.groups[0]!;

  it('traz colocação, atleta, jogos, vitórias, pontos e saldo com sinal', () => {
    expect(group.rows.map((row) => [row.place, row.name, row.played, row.wins, row.points, row.balance])).toEqual([
      [1, 'Ana', 2, 2, 6, '+9'],
      [2, 'Duda', 2, 1, 3, '+3'],
      [3, 'Bia', 2, 1, 3, '-3'],
      [4, 'Cida', 2, 0, 0, '-9'],
    ]);
  });

  it('destaca o próprio atleta e desenha a linha de corte depois de quem passa', () => {
    expect(group.rows.map((row) => row.isMe)).toEqual([true, false, false, false]);
    expect(group.rows.map((row) => row.isCutLine)).toEqual([false, true, false, false]);
    expect(group.rows.map((row) => row.qualifying)).toEqual([true, true, false, false]);
    expect(group.hasCutLine).toBeTrue();
  });

  it('grupo único não é chamado de "Grupo A"; o progresso conta os jogos', () => {
    expect(group.title).toBe('Grupo único');
    expect(group.progressLabel).toBe('2/3 jogos');
    expect(screen.stages[0]!.statusLabel).toBe('Em andamento');
  });

  it('sem segunda fase, a nota da classificatória fala da final no gênero da categoria', () => {
    expect(screen.stages[0]!.note).toBe('As duas melhores fazem a final, cada uma com uma parceira.');
    expect(screenOf(DIRECT_TO_FINAL, [], depsOf({ gender: 'male' })).stages[0]!.note).toBe('Os dois melhores fazem a final, cada um com um parceiro.');
    expect(screen.stages.length).toBe(1);
  });
});

describe('kobPhasesScreenOf — jogos por rodada', () => {
  const screen = screenOf(DIRECT_TO_FINAL, kobGroupGames({ athletes: ['a1', 'a2', 'a3', 'a4'], scores: ['21-15'] }));
  const rounds = screen.stages[0]!.groups[0]!.rounds;

  it('mostra as duas duplas, o placar e quem venceu', () => {
    const game = rounds[0]!.games[0]!;
    expect(rounds[0]?.label).toBe('Rodada 1');
    expect([game.sideA.name, game.sideB.name]).toEqual(['a1 / a4', 'a2 / a3']);
    expect([game.sideA.score, game.sideB.score]).toEqual(['21', '15']);
    expect([game.sideA.won, game.sideB.lost]).toEqual([true, true]);
    expect([game.state, game.stateLabel]).toEqual(['done', 'Encerrada']);
    expect(game.number).toBe('#1');
    expect(game.clickable).toBeTrue();
  });

  it('marca o jogo e o lado do próprio atleta', () => {
    const game = rounds[0]!.games[0]!;
    expect(game.isMine).toBeTrue();
    expect([game.sideA.mine, game.sideB.mine]).toEqual([true, false]);
  });

  it('jogo ainda não disputado não inventa placar', () => {
    const game = rounds[1]!.games[0]!;
    expect([game.sideA.score, game.sideB.score]).toEqual(['—', '—']);
    expect([game.sideA.won, game.sideA.lost]).toEqual([false, false]);
    expect(game.stateLabel).toBe('A definir');
  });

  it('diz quem folga na rodada, pelo nome', () => {
    const five = screenOf({ ...DIRECT_TO_FINAL, groupSize: 5 }, kobGroupGames({ athletes: ['e1', 'a1', 'a2', 'a3', 'a4'] }));
    expect(five.stages[0]!.groups[0]?.rounds[0]?.sitsOutLabel).toBe('Folga: Eva');
    expect(rounds[0]?.sitsOutLabel).toBeNull();
  });
});

describe('kobPhasesScreenOf — segunda fase e final', () => {
  const stage1 = [
    ...kobGroupGames({ athletes: ['a1', 'a2', 'a3', 'a4'], scores: ['21-15', '21-18', '15-21'] }),
    ...kobGroupGames({ athletes: ['b1', 'b2', 'b3', 'b4'], groupId: 'B', firstNumber: 4 }),
  ];
  const vacancy = kobVacancy({ id: 'v1', matchNumber: 7, round: 1, stage: 2, descriptionA: '1ª e 4ª classificadas', descriptionB: '2ª e 3ª classificadas' });

  it('antes do sorteio cada fase explica o que falta, em português', () => {
    const empty = screenOf(WITH_SECOND_STAGE, []);
    expect(empty.stages[0]!.emptyText).toBe('Os grupos aparecem assim que o organizador faz o sorteio.');
    expect(empty.stages[0]!.statusLabel).toBe('A definir');
    expect(empty.stages[1]?.emptyText).toBe('A segunda fase é montada quando a classificatória termina, com 4 atletas.');
    expect(empty.final.emptyText).toBe('A final é montada quando a fase anterior termina.');
    expect(empty.final.game).toBeNull();
    expect(empty.podium).toBeNull();
  });

  it('com dois grupos, cada cartão leva o nome do grupo e a nota explica o corte', () => {
    const screen = screenOf(WITH_SECOND_STAGE, stage1);
    expect(screen.stages[0]!.groups.map((group) => group.title)).toEqual(['Grupo A', 'Grupo B']);
    expect(screen.stages[0]!.note).toContain('4 atletas passam para a segunda fase');
  });

  it('enquanto a segunda fase é vaga, mostra os jogos com o rótulo de cada lado e sem link', () => {
    const screen = screenOf(WITH_SECOND_STAGE, [...stage1, vacancy]);
    const pending = screen.stages[1]!.pendingGroups[0]!.games[0]!;
    expect(screen.stages[1]?.groups).toEqual([]);
    expect(screen.stages[1]?.emptyText).toBeNull();
    expect(screen.stages[1]?.pendingGroups.map((group) => group.label)).toEqual(['Jogos a definir']);
    expect([pending.sideA.name, pending.sideB.name]).toEqual(['1ª e 4ª classificadas', '2ª e 3ª classificadas']);
    expect([pending.sideA.tbd, pending.clickable, pending.isMine]).toEqual([true, false, false]);
  });

  it('final montada: cada finalista com quem escolheu', () => {
    const final = kobFinal({ matchNumber: 4, sideA: ['a4', 'a3'], sideB: ['a1', 'a2'] });
    const screen = screenOf(DIRECT_TO_FINAL, [...stage1.slice(0, 3), final]);
    expect(screen.final.finalists?.map((finalist) => [finalist.name, finalist.partnerLine, finalist.isMe])).toEqual([
      ['Duda', 'com Cida', false],
      ['Ana', 'com Bia', true],
    ]);
    expect(screen.final.game?.matchId).toBe('final');
    expect(screen.podium).toBeNull();
  });

  it('pódio: Rainha, Vice e 3º lugar — a campeã é a finalista, nunca a parceira', () => {
    const final = kobFinal({ matchNumber: 4, sideA: ['a4', 'a3'], sideB: ['a1', 'a2'], score: '18-21' });
    const podium = screenOf(DIRECT_TO_FINAL, [...stage1.slice(0, 3), final]).podium!;
    expect(podium.map((step) => [step.label, step.name, step.partnerLine])).toEqual([
      ['Rainha da Praia', 'Ana', 'com Bia'],
      ['Vice', 'Duda', 'com Cida'],
      ['3º lugar', 'Bia', null],
    ]);
    expect(podium[0]?.isMe).toBeTrue();
  });

  it('pódio no masculino e sem gênero definido', () => {
    const final = kobFinal({ matchNumber: 4, sideA: ['a4', 'a3'], sideB: ['a1', 'a2'], score: '21-18' });
    const matches = [...stage1.slice(0, 3), final];
    expect(screenOf(DIRECT_TO_FINAL, matches, depsOf({ gender: 'male' })).podium?.[0]?.label).toBe('Rei da Praia');
    expect(screenOf(DIRECT_TO_FINAL, matches, depsOf({ gender: 'mixed' })).podium?.[0]?.label).toBe('Rei/Rainha da Praia');
  });
});
