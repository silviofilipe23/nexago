import type { KocRoundState } from '../data/koc';
import type { TournamentMatch } from '../data/matches-repository';
import { buildPodioCard, placarLabel, podioFileName, podioTeamOf, podiumOf } from './podio';

function match(overrides: Partial<TournamentMatch> = {}): TournamentMatch {
  return {
    id: 'm',
    tournamentId: 't1',
    categoryId: 'cat1',
    round: null,
    team1Label: '',
    team2Label: '',
    score: null,
    winnerSide: 1,
    scheduledAt: null,
    court: null,
    status: 'completed',
    teamAId: 'a',
    teamBId: 'b',
    sets: [
      { a: 21, b: 15 },
      { a: 21, b: 18 },
    ],
    courtId: '',
    scheduleEndAt: null,
    dayKey: '',
    bestOf: 3,
    matchType: 'knockout',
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
    ...overrides,
  };
}

const final = (o: Partial<TournamentMatch> = {}) => match({ id: 'f', matchType: 'Final', teamAId: 'campea', teamBId: 'vice', roundNumber: 3, ...o });

describe('podiumOf', () => {
  it('sem Final decidida não há pódio', () => {
    expect(podiumOf([final({ status: 'in_progress' })], 'cat1')).toBeNull();
    expect(podiumOf([final({ winnerSide: null })], 'cat1')).toBeNull();
    expect(podiumOf([final()], 'outra')).toBeNull();
  });

  it('categoria de qualify (só partidas qualify) não tem pódio, mesmo com jogo rotulado Final', () => {
    const matches = [
      match({ id: 'q1', qualify: true, roundNumber: 1 }),
      final({ qualify: true }),
    ];
    expect(podiumOf(matches, 'cat1')).toBeNull();
  });

  it('1º e 2º saem da Final pelo vencedor declarado, não pelo lado', () => {
    const podium = podiumOf([final({ winnerSide: 2 })], 'cat1')!;
    expect(podium.places).toEqual([
      { place: 1, teamIds: ['vice'] },
      { place: 2, teamIds: ['campea'] },
    ]);
  });

  it('3º é o vencedor da disputa de 3º lugar', () => {
    const podium = podiumOf(
      [final(), match({ id: 't', matchType: 'Third Place', teamAId: 'c', teamBId: 'd', winnerSide: 2 })],
      'cat1',
    )!;
    expect(podium.places.at(-1)).toEqual({ place: 3, teamIds: ['d'] });
  });

  it('disputa de 3º ainda não jogada deixa o 3º em aberto — não usa a semifinal', () => {
    const podium = podiumOf(
      [
        final(),
        match({ id: 't', matchType: 'Third Place', teamAId: 'c', teamBId: 'd', status: 'scheduled', winnerSide: null }),
        match({ id: 's1', roundNumber: 2, teamAId: 'campea', teamBId: 'c' }),
      ],
      'cat1',
    )!;
    expect(podium.places.map((p) => p.place)).toEqual([1, 2]);
  });

  it('sem disputa de 3º, os dois perdedores da semifinal dividem o 3º', () => {
    const podium = podiumOf(
      [
        final(),
        match({ id: 'q1', roundNumber: 1, teamAId: 'campea', teamBId: 'x' }),
        match({ id: 's1', roundNumber: 2, teamAId: 'campea', teamBId: 'c' }),
        match({ id: 's2', roundNumber: 2, teamAId: 'd', teamBId: 'vice', winnerSide: 2 }),
      ],
      'cat1',
    )!;
    expect(podium.places.at(-1)).toEqual({ place: 3, teamIds: ['c', 'd'] });
  });

  it('jogo de grupo não conta como semifinal', () => {
    const podium = podiumOf(
      [final(), match({ id: 'g', matchType: 'group', round: 'Grupo A', roundNumber: 9, teamAId: 'campea', teamBId: 'z' })],
      'cat1',
    )!;
    expect(podium.places.map((p) => p.place)).toEqual([1, 2]);
  });

  it('dupla eliminação: 3º é quem perdeu a última rodada da chave dos perdedores', () => {
    const podium = podiumOf(
      [
        final({ matchType: 'Grand Final' }),
        match({ id: 'l1', matchType: 'LB', roundNumber: 1, teamAId: 'y', teamBId: 'z' }),
        match({ id: 'l2', matchType: 'LB', roundNumber: 2, teamAId: 'vice', teamBId: 'e' }),
      ],
      'cat1',
    )!;
    expect(podium.places.at(-1)).toEqual({ place: 3, teamIds: ['e'] });
  });

  it('King of the Court: as três primeiras ativas da tabela final', () => {
    const koc: KocRoundState = {
      teamIds: ['k1', 'k2', 'k3', 'k4'],
      kingTeamId: 'k1',
      challengerTeamId: 'k2',
      queue: [],
      points: {},
      rallies: 0,
      servingTeamId: '',
      clock: null,
      standings: [
        { teamId: 'k1', place: 1, points: 30, crowns: 3, removed: false },
        { teamId: 'k2', place: 2, points: 25, crowns: 1, removed: false },
        { teamId: 'k3', place: 3, points: 20, crowns: 0, removed: true },
        { teamId: 'k4', place: 4, points: 18, crowns: 0, removed: false },
      ],
      qualifiersPerRound: 1,
      teamsPerCourt: 4,
      roundsPerBracket: 1,
      configuredDurationSec: 900,
      rallySeq: 0,
      rallyLog: [],
      roundLabel: 1,
      qualifierSlots: [],
      batteryLabel: 1,
      phases: null,
      maxTeamsPerRound: 5,
    };
    const podium = podiumOf([match({ matchType: 'koc_final', teamAId: '', teamBId: '', winnerSide: null, koc })], 'cat1')!;
    expect(podium.places).toEqual([
      { place: 1, teamIds: ['k1'] },
      { place: 2, teamIds: ['k2'] },
      { place: 3, teamIds: ['k4'] },
    ]);
    expect(placarLabel(podium.placar)).toBe('30 pts · 3 coroas');
  });
});

describe('placarLabel', () => {
  it('sets na perspectiva do campeão', () => {
    const podium = podiumOf([final({ winnerSide: 2, sets: [{ a: 15, b: 21 }, { a: 21, b: 19 }, { a: 10, b: 15 }] })], 'cat1')!;
    expect(placarLabel(podium.placar)).toBe('2 × 1 · 21-15  19-21  15-10');
  });
});

describe('dados da arte', () => {
  it('dupla vira os dois atletas (primeiro + último nome); trio nomeado usa o nome da equipe', () => {
    const dupla = podioTeamOf(
      'a',
      { teamName: 'Maria / Ana', members: [{ name: 'Maria Eduarda da Silva', photoUrl: 'u1' }, { name: 'Ana Paula Souza Júnior', photoUrl: null }] },
      '',
    );
    expect(dupla.label).toBe('Maria Silva / Ana Souza');
    expect(dupla.players.map((p) => p.initials)).toEqual(['MS', 'AS']);

    const trio = podioTeamOf(
      'b',
      { teamName: 'Areia Quente', members: [{ name: 'A B', photoUrl: null }, { name: 'C D', photoUrl: null }, { name: 'E F', photoUrl: null }] },
      '',
    );
    expect(trio.label).toBe('Areia Quente');
    expect(trio.players).toHaveSize(3);
  });

  it('sem perfis resolvidos, separa os atletas pelo rótulo da partida', () => {
    const team = podioTeamOf('a', undefined, 'Ana Lima / Bia Souza');
    expect(team.label).toBe('Ana Lima / Bia Souza');
    expect(team.players.map((p) => p.initials)).toEqual(['AL', 'BS']);
    expect(podioTeamOf('b', undefined, '').label).toBe('Dupla');
  });

  it('monta o card com rótulos de fallback e nome de arquivo', () => {
    const podium = podiumOf([final({ team1Label: 'Ana / Bia', team2Label: 'Cris / Duda' })], 'cat1')!;
    const card = buildPodioCard(
      { name: 'Copa Verão', sportLabel: 'Vôlei de praia', startAt: new Date(2026, 11, 12), endAt: new Date(2026, 11, 14), city: 'Goiânia', location: null },
      'Feminino Open',
      podium,
      new Map(),
      new Map([
        ['campea', 'Ana / Bia'],
        ['vice', 'Cris / Duda'],
      ]),
    );
    expect(card.places.map((p) => p.teams[0]!.label)).toEqual(['Ana / Bia', 'Cris / Duda']);
    expect(card.dateLabel).toContain('12–14');
    expect(card.location).toBe('Goiânia');
    expect(podioFileName(card, 'campeoes')).toBe('podio-copa-verao-feminino-open-campeoes.png');
    expect(podioFileName(card, 'podio', 'feed')).toBe('podio-copa-verao-feminino-open-podio-feed.png');
  });
});
