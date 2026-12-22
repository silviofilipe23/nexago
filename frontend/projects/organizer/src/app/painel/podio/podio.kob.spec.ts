import type { KobFinalSnapshot } from '../data/kob-category';
import type { KobMatchState } from '../data/kob';
import type { TournamentMatch } from '../data/matches-repository';
import { buildPodioCard, isKobFinalStale, kobPodium, matchLabelsByTeam, podiumOf } from './podio';

const KOB_FINAL: KobMatchState = {
  stage: null,
  groupId: '',
  sideA: ['marina', 'nanda'],
  sideB: ['bia', 'lu'],
  sitsOut: [],
  slots: null,
  finalists: { A: 'marina', B: 'bia' },
  isFinal: true,
  isPlaceholder: false,
};

const SNAPSHOT: KobFinalSnapshot = { finalists: ['marina', 'bia'], partners: ['nanda', 'lu'], third: 'carol' };

function kobFinal(overrides: Partial<TournamentMatch> = {}): TournamentMatch {
  return {
    id: 'f',
    tournamentId: 't1',
    categoryId: 'rainha',
    round: null,
    team1Label: 'Marina Costa / Nanda Reis',
    team2Label: 'Bia Lopes / Lu Prado',
    score: null,
    winnerSide: 1,
    scheduledAt: null,
    court: null,
    status: 'completed',
    teamAId: 'lado-a',
    teamBId: 'lado-b',
    sets: [{ a: 21, b: 19 }],
    courtId: '',
    scheduleEndAt: null,
    dayKey: '',
    bestOf: 1,
    matchType: 'kob_final',
    roundNumber: 1,
    matchNumber: 1,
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
    kob: KOB_FINAL,
    ...overrides,
  };
}

const idsByPlace = (podium: ReturnType<typeof kobPodium>) => podium?.places.map((p) => [p.place, ...p.teamIds]);

describe('pódio do Rei/Rainha da Praia', () => {
  it('vitória do lado A: a finalista do lado A é a campeã, sem as parceiras', () => {
    const podium = kobPodium(kobFinal(), SNAPSHOT);
    expect(idsByPlace(podium)).toEqual([[1, 'marina'], [2, 'bia'], [3, 'carol']]);
    const everyone = podium!.places.flatMap((p) => p.teamIds);
    expect(everyone).not.toContain('nanda');
    expect(everyone).not.toContain('lu');
  });

  it('vitória do lado B inverte 1º e 2º e o placar', () => {
    const podium = kobPodium(kobFinal({ winnerSide: 2, sets: [{ a: 19, b: 21 }] }), SNAPSHOT);
    expect(idsByPlace(podium)).toEqual([[1, 'bia'], [2, 'marina'], [3, 'carol']]);
    expect(podium!.placar).toEqual({ tipo: 'sets', vencidosCampeao: 1, vencidosVice: 0, sets: [{ campeao: 21, vice: 19 }] });
  });

  it('final não jogada ou sem vencedor não tem pódio', () => {
    expect(kobPodium(kobFinal({ status: 'in_progress' }), SNAPSHOT)).toBeNull();
    expect(kobPodium(kobFinal({ winnerSide: null }), SNAPSHOT)).toBeNull();
  });

  it('sem kobFinal, 1º e 2º saem da partida e o 3º fica vazio', () => {
    expect(idsByPlace(kobPodium(kobFinal(), null))).toEqual([[1, 'marina'], [2, 'bia']]);
    expect(idsByPlace(kobPodium(kobFinal(), { ...SNAPSHOT, third: null }))).toEqual([[1, 'marina'], [2, 'bia']]);
  });

  it('partida sem finalistas usa os do retrato da final; sem nenhum dos dois, não chuta', () => {
    const match = kobFinal({ kob: { ...KOB_FINAL, finalists: null } });
    expect(idsByPlace(kobPodium(match, SNAPSHOT))).toEqual([[1, 'marina'], [2, 'bia'], [3, 'carol']]);
    expect(kobPodium(match, null)).toBeNull();
  });

  it('final por W.O. dá o mesmo pódio e a arte diz W.O. em vez de 0 × 0', () => {
    const podium = podiumOf([kobFinal({ sets: [], walkover: true })], 'rainha', SNAPSHOT)!;
    expect(idsByPlace(podium)).toEqual([[1, 'marina'], [2, 'bia'], [3, 'carol']]);
    const card = buildPodioCard(
      { name: 'Open', sportLabel: 'Vôlei de praia', startAt: null, endAt: null, city: null, location: null },
      'Rainha',
      podium,
      new Map(),
      new Map(),
      { championTitle: 'Rainha da Praia', emptyLabel: 'Atleta' },
    );
    expect(card.finalLabel).toBe('W.O.');
    expect(card.championTitle).toBe('Rainha da Praia');
    expect(card.places[0]!.teams[0]!.label).toBe('Atleta');
  });

  it('os rótulos são de cada atleta, não da dupla do jogo', () => {
    const labels = matchLabelsByTeam([kobFinal()]);
    expect(labels.get('marina')).toBe('Marina Costa');
    expect(labels.get('lu')).toBe('Lu Prado');
    expect([...labels.values()].some((label) => label.includes('/'))).toBeFalse();
  });

  it('retrato ausente ou de outra final é velho e não dá o 3º lugar', () => {
    const other: KobFinalSnapshot = { ...SNAPSHOT, finalists: ['marina', 'duda'] };
    expect(isKobFinalStale(kobFinal(), SNAPSHOT)).toBeFalse();
    expect(isKobFinalStale(kobFinal(), null)).toBeTrue();
    expect(isKobFinalStale(kobFinal(), other)).toBeTrue();
    expect(idsByPlace(podiumOf([kobFinal()], 'rainha', other))).toEqual([[1, 'marina'], [2, 'bia']]);
  });
});
