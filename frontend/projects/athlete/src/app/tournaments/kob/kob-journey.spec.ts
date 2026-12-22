import type { KobConfig, KobWordGender } from '@nexago/king-of-beach';
import type { TournamentMatch } from '../../data/matches-repository';
import type { KobCategoryPlan } from '../../data/tournaments-repository';
import { nextMatchOf } from '../tournament-live.selectors';
import { kobPhasesOf } from './kob-category';
import { kobAthleteStandingLineOf, kobJourneyOf } from './kob-journey';
import { kobFinal, kobGroupGames, kobVacancy } from './kob-testing';

const NAMES: Record<string, string> = { a1: 'Ana', a2: 'Bia', a3: 'Cida', a4: 'Duda', a5: 'Eva' };
const DIRECT: KobConfig = { groupCount: 1, groupSize: 4, qualifiers: 0, pointsPerWin: 3 };
const TWO_STAGES: KobConfig = { groupCount: 2, groupSize: 4, qualifiers: 4, pointsPerWin: 3 };
const GROUP = ['a1', 'a2', 'a3', 'a4'];
/** Rodízio de 4: (a1,a4)×(a2,a3), (a1,a2)×(a3,a4), (a1,a3)×(a2,a4). Ana vence as três. */
const ANA_WINS = ['21-10', '21-12', '21-19'];

function phasesOf(config: KobConfig, matches: readonly TournamentMatch[], plan: Partial<KobCategoryPlan> = {}) {
  return kobPhasesOf({ kob: { config, groups: [], builtStages: [], final: null, ...plan } }, matches)!;
}

function journeyOf(me: string, config: KobConfig, matches: readonly TournamentMatch[], gender: KobWordGender = 'female', plan: Partial<KobCategoryPlan> = {}) {
  const myAthleteIds = new Set([me]);
  const nameOf = (id: string): string => NAMES[id] ?? id;
  const deps = {
    gender,
    myAthleteIds,
    athleteNameOf: nameOf,
    sideNameOf: (m: TournamentMatch, side: 'A' | 'B') => (side === 'A' ? m.kob!.sideA : m.kob!.sideB).map(nameOf).join(' / '),
  };
  return kobJourneyOf(deps, phasesOf(config, matches, plan), nextMatchOf(matches, myAthleteIds));
}

describe('kobJourneyOf — no grupo', () => {
  it('antes da estreia: quem passa e com quem joga a primeira rodada', () => {
    const view = journeyOf('a1', DIRECT, kobGroupGames({ athletes: GROUP }));
    expect(view?.kicker).toBe('Classificatória');
    expect(view?.title).toBe('Seu grupo está definido.');
    expect(view?.text).toBe('As 2 primeiras vão à final.');
    expect(view?.standingLine).toBeNull();
    expect(view?.nextGameLine).toBe('Rodada 1: você joga com Duda contra Bia / Cida.');
  });

  it('com o grupo em andamento, diz a posição individual e a próxima dupla', () => {
    const view = journeyOf('a1', DIRECT, kobGroupGames({ athletes: GROUP, scores: ['21-10'] }));
    expect(view?.title).toBe('Você está em 1º lugar entre 4.');
    expect(view?.standingLine).toBe('1 vitória em 1 jogo');
    expect(view?.nextGameLine).toBe('Rodada 2: você joga com Bia contra Cida / Duda.');
    expect(view?.isOver).toBeFalse();
  });

  it('avisa a folga que ainda vem e esquece a que já passou', () => {
    const games = kobGroupGames({ athletes: [...GROUP, 'a5'] });
    const resting = games.find((m) => m.kob!.sitsOut.includes('a1'))!;
    expect(journeyOf('a1', { ...DIRECT, groupSize: 5 }, games)?.restLine).toBe(`Você folga na rodada ${resting.round}.`);
    const played = kobGroupGames({ athletes: [...GROUP, 'a5'], scores: games.map((m) => (m.round <= resting.round ? '21-15' : null)) });
    expect(journeyOf('a1', { ...DIRECT, groupSize: 5 }, played)?.restLine).toBeNull();
  });

  it('quem não está em nenhum grupo não tem campanha', () => {
    expect(journeyOf('fora', DIRECT, kobGroupGames({ athletes: GROUP }))).toBeNull();
    expect(journeyOf('a1', DIRECT, [])).toBeNull();
  });
});

describe('kobJourneyOf — fim do grupo', () => {
  const groupA = kobGroupGames({ athletes: GROUP, scores: ANA_WINS });
  const groupB = (scores: readonly string[]) => kobGroupGames({ athletes: ['b1', 'b2', 'b3', 'b4'], groupId: 'B', firstNumber: 4, scores });
  const vacancy = kobVacancy({ id: 'v', matchNumber: 7, round: 1, stage: 2, descriptionA: '1º classificado / 4º classificado', descriptionB: '2º classificado / 3º classificado' });

  it('finalista pela tabela: quem escolhe primeiro, e que o organizador é quem registra', () => {
    const first = journeyOf('a1', DIRECT, groupA);
    expect(first?.title).toBe('Pela tabela, você está na final!');
    expect(first?.text).toBe('Classificatória: 1º lugar, 3 vitórias em 3 jogos. Você escolhe primeiro a parceira da final. Fale com o organizador: é ele quem registra.');
    const runner = phasesOf(DIRECT, groupA).stages[0]!.ranking[1]!;
    expect(journeyOf(runner, DIRECT, groupA, 'male')?.text).toContain('O outro finalista escolhe o parceiro primeiro, depois é a sua vez.');
  });

  it('fora do corte, mas a final ainda não foi montada: pode ser escolhida', () => {
    const last = phasesOf(DIRECT, groupA).stages[0]!.ranking[3]!;
    const view = journeyOf(last, DIRECT, groupA);
    expect(view?.title).toBe('Pela tabela, você ficou fora da final.');
    expect(view?.text).toContain('Uma finalista ainda pode escolher você para a final.');
    expect(view?.isOver).toBeFalse();
  });

  it('com outro grupo em jogo, a vaga direta já vale e a vaga por campanha fica em aberto', () => {
    expect(journeyOf('a1', TWO_STAGES, [...groupA, ...groupB([]), vacancy])?.title).toBe('Pela tabela, você passa para a segunda fase.');
    const second = phasesOf(TWO_STAGES, groupA).stages[0]!.groups[0]!.rows[1]!.teamId;
    expect(journeyOf(second, { ...TWO_STAGES, qualifiers: 3 }, [...groupA, ...groupB([]), vacancy])?.title).toBe('Sua vaga depende dos outros grupos.');
  });

  it('segunda fase montada sem o atleta: a campanha acabou na classificatória', () => {
    const second = kobGroupGames({ athletes: ['a1', 'b1', 'b2', 'b3'], stage: 2, groupId: '2', firstNumber: 7 });
    const out = journeyOf('a4', TWO_STAGES, [...groupA, ...groupB(ANA_WINS), ...second]);
    expect(out?.title).toBe('Sua campanha terminou na classificatória.');
    expect(out?.isOver).toBeTrue();
    const inside = journeyOf('a1', TWO_STAGES, [...groupA, ...groupB(ANA_WINS), ...second]);
    expect(inside?.kicker).toBe('Segunda fase');
    expect(inside?.isOver).toBeFalse();
  });
});

describe('kobJourneyOf — final', () => {
  const groupA = kobGroupGames({ athletes: GROUP, scores: ANA_WINS });
  const final = (score?: string) => [...groupA, kobFinal({ matchNumber: 4, sideA: ['a1', 'a3'], sideB: ['a2', 'a4'], score })];

  it('antes do jogo, a finalista joga pelo título e a parceira joga pelo título da finalista', () => {
    const finalist = journeyOf('a1', DIRECT, final());
    expect(finalist?.title).toBe('Você está na final!');
    expect(finalist?.text).toBe('Você joga com Cida contra Bia / Duda. Se vencer, você é a Rainha da Praia.');
    expect([finalist?.isFinalist, finalist?.guaranteedPlace]).toEqual([true, 2]);
    const partner = journeyOf('a3', DIRECT, final());
    expect(partner?.title).toBe('Você joga a final com Ana.');
    expect(partner?.text).toBe('Vocês enfrentam Bia / Duda. Se vencerem, o título é de Ana.');
    expect([partner?.isFinalist, partner?.guaranteedPlace]).toEqual([false, null]);
  });

  it('depois do jogo, só a finalista vencedora é a Rainha da Praia', () => {
    const plan = { final: { finalists: ['a1', 'a2'] as [string, string], partners: ['a3', 'a4'] as [string, string], third: 'a4' } } as unknown as Partial<KobCategoryPlan>;
    const titles = GROUP.map((id) => journeyOf(id, DIRECT, final('21-12'), 'female', plan));
    expect(titles.map((view) => view?.title)).toEqual(['Você é a Rainha da Praia!', 'Você terminou em 2º lugar.', 'Você jogou a final com Ana.', 'Você terminou em 3º lugar.']);
    expect(titles.map((view) => view?.guaranteedPlace)).toEqual([1, 2, null, 3]);
    expect(titles[2]?.text).toBe('Vocês venceram a final, e o título é de Ana.');
    expect(titles.every((view) => view?.isOver)).toBeTrue();
  });

  it('o título concorda com o gênero da categoria', () => {
    expect(journeyOf('a1', DIRECT, final('21-12'), 'male')?.title).toBe('Você é o Rei da Praia!');
    expect(journeyOf('a1', DIRECT, final('21-12'), 'mixed')?.title).toBe('Você venceu a final!');
  });
});

describe('kobAthleteStandingLineOf', () => {
  it('conta a campanha do atleta na fase do jogo, e na final a última fase dele', () => {
    const phases = phasesOf(DIRECT, kobGroupGames({ athletes: GROUP, scores: ['21-10'] }));
    expect(kobAthleteStandingLineOf(phases, 'a1', 1)).toBe('Classificatória: 1º lugar, 1 vitória em 1 jogo.');
    expect(kobAthleteStandingLineOf(phases, 'a1', null)).toBe('Classificatória: 1º lugar, 1 vitória em 1 jogo.');
    expect(kobAthleteStandingLineOf(phases, 'a1', 2)).toBeNull();
    expect(kobAthleteStandingLineOf(phasesOf(DIRECT, kobGroupGames({ athletes: GROUP })), 'a1', 1)).toBe('Classificatória: ainda não jogou nesta fase.');
  });
});
