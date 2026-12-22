import type { KobMatchState } from '../data/kob';
import type { KobCategoryOps } from '../data/kob-category';
import type { TournamentMatch } from '../data/matches-repository';
import { buildKobPodioView } from './kob-podio-view';

type Side = [string, string];

let sequence = 0;

function game(stage: number | null, groupId: string, A: Side, B: Side, points: [number, number] | null, over: Partial<TournamentMatch> = {}): TournamentMatch {
  sequence += 1;
  const kob: KobMatchState = {
    stage,
    groupId,
    sideA: A,
    sideB: B,
    sitsOut: [],
    slots: null,
    finalists: stage === null ? { A: A[0], B: B[0] } : null,
    isFinal: stage === null,
    isPlaceholder: false,
  };
  return {
    id: `m${sequence}`,
    tournamentId: 't1',
    categoryId: 'cat',
    round: null,
    team1Label: '',
    team2Label: '',
    score: null,
    winnerSide: points && points[1] > points[0] ? 2 : 1,
    scheduledAt: null,
    court: null,
    status: 'completed',
    teamAId: 'x',
    teamBId: 'y',
    sets: points ? [{ a: points[0], b: points[1] }] : [],
    courtId: '',
    scheduleEndAt: null,
    dayKey: '',
    bestOf: 1,
    matchType: stage === null ? 'kob_final' : 'kob_group',
    roundNumber: sequence,
    matchNumber: sequence,
    winnerAdvanceMatchNumber: null,
    winnerAdvanceSlot: null,
    loserAdvanceMatchNumber: null,
    liveScore: null,
    currentSetIndex: null,
    servingTeamId: '',
    servingPlayerSlot: 0,
    medicalTimeout: null,
    matchStartedAt: null,
    matchEndedAt: null,
    kob,
    ...over,
  };
}

const NAMES: Record<string, string> = {
  ma: 'Marina Costa', bi: 'Bia Lopes', ca: 'Carol Dias', na: 'Nanda Reis',
  lu: 'Lu Prado', el: 'Elisa Melo', ju: 'Júlia Paz', ra: 'Rafa Nunes',
};
const nameOf = (id: string): string => NAMES[id] ?? '';

const CONFIG = { groupCount: 2, groupSize: 4, qualifiers: 4, pointsPerWin: 3 };
const OPS: KobCategoryOps = {
  config: CONFIG,
  groups: [{ id: 'A', teamIds: ['ma', 'bi', 'na', 'el'] }, { id: 'B', teamIds: ['ca', 'lu', 'ju', 'ra'] }],
  builtStages: [{ stage: 2, qualified: ['ma', 'ca', 'bi', 'lu'], groups: [{ id: '2', teamIds: ['ma', 'ca', 'bi', 'lu'] }] }],
  final: { finalists: ['bi', 'ma'], partners: ['ju', 'na'], third: 'ca' },
};

function matches(): TournamentMatch[] {
  return [
    game(1, 'A', ['ma', 'bi'], ['na', 'el'], [21, 10]),
    game(1, 'A', ['ma', 'na'], ['bi', 'el'], [21, 15]),
    game(1, 'A', ['ma', 'el'], ['bi', 'na'], [21, 18]),
    game(2, '2', ['bi', 'ca'], ['ma', 'lu'], [21, 19]),
    game(2, '2', ['bi', 'ma'], ['ca', 'lu'], [21, 18]),
    game(2, '2', ['bi', 'lu'], ['ca', 'ma'], [21, 20]),
    game(null, '', ['bi', 'ju'], ['ma', 'na'], [19, 21]),
  ];
}

const category = (gender: string, kobOps: KobCategoryOps | null = OPS) => ({ id: 'cat', gender, kobOps });

describe('visão do pódio do Rei/Rainha da Praia', () => {
  it('monta os degraus com o papel de cada atleta', () => {
    const view = buildKobPodioView(matches(), category('female'), nameOf)!;
    expect(view.places.map((p) => [p.place, p.athleteId, p.role, p.note])).toEqual([
      [1, 'ma', 'Rainha da Praia', 'Venceu a final com Nanda'],
      [2, 'bi', 'Vice', 'Finalista do outro lado'],
      [3, 'ca', '3º lugar', '3ª da segunda fase'],
    ]);
  });

  it('conta a campanha fase por fase, com parceira e placar pela visão da campeã', () => {
    const { campaign } = buildKobPodioView(matches(), category('female'), nameOf)!;
    expect(campaign.title).toBe('Campanha da Rainha');
    expect(campaign.phases.map((p) => [p.title, p.detail, p.summary])).toEqual([
      ['Classificatória', '1ª do Grupo A', '3 V em 3'],
      ['Segunda fase', '2ª colocada, saldo 0', '1 V em 3'],
      ['Final', 'com Nanda Reis', '21–19'],
    ]);
    expect(campaign.phases[1]!.games.map((g) => [g.partner, g.score, g.won])).toEqual([
      ['Lu Prado', '19–21', false],
      ['Bia Lopes', '21–18', true],
      ['Carol Dias', '20–21', false],
    ]);
  });

  it('mostra onde cada parceira da final parou', () => {
    const { partners } = buildKobPodioView(matches(), category('female'), nameOf)!;
    expect(partners.title).toBe('Quem entrou só como parceira');
    expect(partners.rows).toEqual([
      { athleteId: 'na', name: 'Nanda Reis', note: 'Jogou com Marina', placement: '3ª do Grupo A' },
      { athleteId: 'ju', name: 'Júlia Paz', note: 'Jogou com Bia', placement: '3ª do Grupo B' },
    ]);
  });

  it('concorda com a categoria masculina', () => {
    const view = buildKobPodioView(matches(), category('male'), nameOf)!;
    expect(view.campaign.title).toBe('Campanha do Rei');
    expect(view.partners.title).toBe('Quem entrou só como parceiro');
    expect(view.places[0]!.role).toBe('Rei da Praia');
    expect(view.campaign.phases[1]!.detail).toBe('2º colocado, saldo 0');
  });

  it('grupo único: sem segunda fase, o 3º vem do grupo', () => {
    const single: KobCategoryOps = { ...OPS, config: { ...CONFIG, groupCount: 1, qualifiers: 0 }, groups: [OPS.groups[0]!], builtStages: [], final: { finalists: ['ma', 'bi'], partners: ['na', 'el'], third: 'na' } };
    const played = [...matches().slice(0, 3), game(null, '', ['ma', 'na'], ['bi', 'el'], [21, 12])];
    const view = buildKobPodioView(played, category('female', single), nameOf)!;
    expect(view.campaign.phases.map((p) => p.title)).toEqual(['Classificatória', 'Final']);
    expect(view.places[2]!.note).toBe('3ª do Grupo A');
  });

  it('final por W.O. não inventa placar', () => {
    const played = [...matches().slice(0, 6), game(null, '', ['ma', 'na'], ['bi', 'ju'], null, { walkover: true })];
    const view = buildKobPodioView(played, category('female'), nameOf)!;
    expect(view.campaign.phases.at(-1)!.summary).toBe('W.O.');
  });

  it('sem categoryOps, os grupos saem dos jogos e o 3º fica de fora', () => {
    const view = buildKobPodioView(matches(), category('female', null), nameOf)!;
    expect(view.places.map((p) => p.place)).toEqual([1, 2]);
    expect(view.campaign.phases[0]!.detail).toBe('1ª do Grupo A');
    expect(view.partners.rows[0]!.placement).toBe('3ª do Grupo A');
  });

  it('final não decidida: nada a mostrar', () => {
    expect(buildKobPodioView(matches().slice(0, 6), category('female'), nameOf)).toBeNull();
  });
});
