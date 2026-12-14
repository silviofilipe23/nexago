import { buildGroupStandings, type GroupStanding, type TournamentMatch } from '../../data/matches-repository';
import type { TournamentLiveStore } from '../tournament-live.store';
import {
  focusViewContextOf,
  liveRowsOf,
  lossesOf,
  nextMatchViewOf,
  qualificationNoteOf,
  standingLineOf,
  standingsViewOf,
  timelineOf,
  type FocusViewContext,
} from './focus-views';

function match(partial: Partial<TournamentMatch> & Pick<TournamentMatch, 'id'>): TournamentMatch {
  return {
    tournamentId: 't1',
    categoryId: 'c1',
    round: 1,
    matchType: 'group',
    poolId: 'pool-a',
    teamAId: 'A',
    teamBId: 'B',
    teamADescription: null,
    teamBDescription: null,
    status: 'Scheduled',
    resultA: null,
    resultB: null,
    sets: [],
    winnerId: null,
    isGroupMatch: true,
    matchNumber: 1,
    winnerAdvanceMatchNumber: null,
    winnerAdvanceSlot: null,
    scheduleTime: null,
    courtName: null,
    liveScore: null,
    matchStartedAt: null,
    checkIn: { teamA: null, teamB: null },
    queueStatus: null,
    bestOf: 3,
    currentSetIndex: null,
    ...partial,
  };
}

/** 14:00 em São Paulo (UTC-3) no dia 29/08/2026 — o "agora" fixo usado nos testes que precisam dele. */
const NOW = new Date('2026-08-29T14:00:00Z');

function ctxOf(partial: Partial<FocusViewContext> & Pick<FocusViewContext, 'matches'>): FocusViewContext {
  return {
    myTeamIds: new Set(['teamMine']),
    duoNameOf: (teamId, fallback) => (teamId ? `Dupla ${teamId}` : (fallback ?? 'A definir')),
    duoPlayersOf: () => [
      { initial: 'MA', photo: null },
      { initial: 'EN', photo: null },
    ],
    isMyTeam: (teamId) => teamId === 'teamMine',
    standingsOf: (): GroupStanding[] => [],
    nextMatch: null,
    ...partial,
  };
}

describe('nextMatchViewOf', () => {
  it('devolve null sem próxima partida', () => {
    expect(nextMatchViewOf(ctxOf({ matches: [] }), NOW)).toBeNull();
  });

  it('monta horário, quadra e lados a partir da partida', () => {
    const m = match({ id: 'm1', teamAId: 'teamMine', teamBId: 'teamRival', courtName: '3', scheduleTime: new Date('2026-08-29T15:10:00Z') });
    const view = nextMatchViewOf(ctxOf({ matches: [m], nextMatch: m }), NOW);
    expect(view?.matchId).toBe('m1');
    expect(view?.courtLabel).toBe('Quadra 3');
    expect(view?.sideA.isMe).toBe(true);
    expect(view?.sideB.isMe).toBe(false);
  });

  it('em quadra não mostra contagem regressiva', () => {
    const m = match({ id: 'm1', status: 'in progress', teamAId: 'teamMine', teamBId: 'teamRival', scheduleTime: new Date('2026-08-29T13:00:00Z') });
    const view = nextMatchViewOf(ctxOf({ matches: [m], nextMatch: m }), NOW);
    expect(view?.live).toBe(true);
    expect(view?.countdown).toBeNull();
  });
});

describe('timelineOf', () => {
  it('marca a partida encerrada com o resultado sob a ótica do atleta', () => {
    const done = match({
      id: 'm1',
      status: 'completed',
      teamAId: 'teamMine',
      teamBId: 'teamRival',
      winnerId: 'teamMine',
      sets: [{ a: 21, b: 15 }, { a: 21, b: 12 }],
      scheduleTime: new Date('2026-08-29T12:00:00Z'),
    });
    const [entry] = timelineOf(ctxOf({ matches: [done] }), [done]);
    expect(entry?.state).toBe('done');
    expect(entry?.outcome).toBe('win');
  });

  it('marca como "next" a partida que é a próxima do atleta', () => {
    const upcoming = match({ id: 'm2', teamAId: 'teamMine', teamBId: 'teamRival', scheduleTime: new Date('2026-08-29T15:00:00Z') });
    const [entry] = timelineOf(ctxOf({ matches: [upcoming], nextMatch: upcoming }), [upcoming]);
    expect(entry?.state).toBe('next');
  });

  it('partida sem horário entra com time nulo — o template desenha "—", não um relógio vazio', () => {
    const semHorario = match({ id: 'm3', teamAId: 'teamMine', teamBId: 'teamRival' });
    const [entry] = timelineOf(ctxOf({ matches: [semHorario] }), [semHorario]);
    expect(entry?.time).toBeNull();
  });

  it('partida com horário segue trazendo o rótulo do relógio', () => {
    const comHorario = match({ id: 'm4', teamAId: 'teamMine', teamBId: 'teamRival', scheduleTime: new Date('2026-08-29T15:00:00Z') });
    const [entry] = timelineOf(ctxOf({ matches: [comHorario] }), [comHorario]);
    expect(entry?.time).not.toBeNull();
  });

  it('inverte o placar quando o atleta está do lado B — mySetLine não pode ficar sob o lado A', () => {
    const done = match({
      id: 'm1',
      status: 'completed',
      teamAId: 'teamRival',
      teamBId: 'teamMine',
      winnerId: 'teamMine',
      sets: [
        { a: 15, b: 21 },
        { a: 19, b: 21 },
      ],
      scheduleTime: new Date('2026-08-29T12:00:00Z'),
    });
    const [entry] = timelineOf(ctxOf({ matches: [done] }), [done]);
    expect(entry?.outcome).toBe('win');
    expect(entry?.outcomeLabel).toBe('V 2–0');
  });
});

describe('liveRowsOf', () => {
  it('filtra as partidas ao vivo pela categoria informada', () => {
    const live = match({ id: 'm1', categoryId: 'c1', status: 'in progress' });
    const otherCategory = match({ id: 'm2', categoryId: 'c2', status: 'in progress' });
    const rows = liveRowsOf(ctxOf({ matches: [live, otherCategory] }), 'c1');
    expect(rows.map((r) => r.matchId)).toEqual(['m1']);
  });

  it('sem categoria devolve o torneio inteiro', () => {
    const live = match({ id: 'm1', categoryId: 'c1', status: 'in progress' });
    const rows = liveRowsOf(ctxOf({ matches: [live] }), null);
    expect(rows.map((r) => r.matchId)).toEqual(['m1']);
  });
});

describe('standingLineOf / lossesOf', () => {
  it('devolve null sem teamId ou poolId', () => {
    expect(standingLineOf(ctxOf({ matches: [] }), '', 'pool-a')).toBeNull();
    expect(standingLineOf(ctxOf({ matches: [] }), 'teamMine', '')).toBeNull();
  });

  it('monta a linha de posição a partir da classificação e conta as derrotas encerradas no grupo', () => {
    const standings: GroupStanding[] = [
      { teamId: 'teamMine', wins: 2, losses: 1, setsWon: 4, setsLost: 2, gamesWon: 0, gamesLost: 0, points: 6 },
    ];
    const lost = match({ id: 'm1', poolId: 'pool-a', status: 'completed', teamAId: 'teamMine', teamBId: 'teamRival', winnerId: 'teamRival' });
    const ctx = ctxOf({ matches: [lost], standingsOf: () => standings });
    expect(standingLineOf(ctx, 'teamMine', 'pool-a')).toBe('1º do grupo · 2V 1D');
    expect(lossesOf(ctx, 'pool-a', 'teamMine')).toBe(1);
  });
});

describe('standingsViewOf', () => {
  it('devolve lista vazia sem grupo em foco', () => {
    expect(standingsViewOf(ctxOf({ matches: [] }), '', 2, null)).toEqual([]);
  });

  it('marca a linha do atleta e quem se classifica pela posição', () => {
    const standings: GroupStanding[] = [
      { teamId: 'teamMine', wins: 2, losses: 0, setsWon: 4, setsLost: 0, gamesWon: 0, gamesLost: 0, points: 6 },
      { teamId: 'teamRival', wins: 0, losses: 2, setsWon: 0, setsLost: 4, gamesWon: 0, gamesLost: 0, points: 0 },
    ];
    const rows = standingsViewOf(ctxOf({ matches: [], standingsOf: () => standings }), 'pool-a', 1, 'teamMine');
    expect(rows[0]).toEqual(jasmine.objectContaining({ rank: 1, isMe: true, qualifies: true, wins: 2, sets: '4–0' }));
    expect(rows[1]).toEqual(jasmine.objectContaining({ rank: 2, isMe: false, qualifies: false }));
  });

  it('losses vem das partidas encerradas do grupo, não do campo bruto da classificação', () => {
    // O campo `losses` do standing bruto propositalmente NÃO bate com a contagem real — se
    // `standingsViewOf` algum dia passar a repassar `s.losses` direto em vez de recalcular via
    // `lossesOf`, este teste denuncia.
    const standings: GroupStanding[] = [{ teamId: 'teamMine', wins: 2, losses: 5, setsWon: 4, setsLost: 2, gamesWon: 0, gamesLost: 0, points: 6 }];
    const lost = match({ id: 'm1', poolId: 'pool-a', status: 'completed', teamAId: 'teamMine', teamBId: 'teamRival', winnerId: 'teamRival' });
    const rows = standingsViewOf(ctxOf({ matches: [lost], standingsOf: () => standings }), 'pool-a', 1, 'teamMine');
    expect(rows[0]?.losses).toBe(1);
  });
});

/** Modo "melhores campanhas": o destaque e a nota nunca saem da colocação no grupo — só de quem
 *  o servidor já escalou no mata-mata (ver `qualificationOf`). */
describe('melhores campanhas — standingsViewOf / qualificationNoteOf', () => {
  const standings: GroupStanding[] = [
    { teamId: 'teamRival', wins: 2, losses: 0, setsWon: 4, setsLost: 0, gamesWon: 0, gamesLost: 0, points: 6 },
    { teamId: 'teamMine', wins: 0, losses: 2, setsWon: 0, setsLost: 4, gamesWon: 0, gamesLost: 0, points: 0 },
  ];
  const groupDone = match({ id: 'g1', poolId: 'pool-a', status: 'completed', teamAId: 'teamMine', teamBId: 'teamRival', winnerId: 'teamRival' });
  const groupPending = match({ id: 'g2', poolId: 'pool-a', status: 'Scheduled', teamAId: 'teamMine', teamBId: 'teamRival' });
  const bracket = (id: string, teamAId: string, teamBId: string) =>
    match({ id, poolId: '', isGroupMatch: false, matchType: 'knockout', round: 2, teamAId, teamBId });
  const category = { qualifiersPerGroup: 1, overallQualifiers: 4 };
  const noteOf = (matches: TournamentMatch[]) =>
    qualificationNoteOf(ctxOf({ matches, standingsOf: () => standings }), 'pool-a', category, 'teamMine');

  it('melhores campanhas: grupo em andamento não destaca ninguém pela posição', () => {
    const rows = standingsViewOf(ctxOf({ matches: [groupPending], standingsOf: () => standings }), 'pool-a', 1, 'teamMine', 4);
    expect(rows.map((r) => r.qualifies)).toEqual([false, false]);
  });

  it('melhores campanhas: destaca quem já está no mata-mata, seja qual for a posição no grupo', () => {
    const matches = [groupDone, bracket('semi-1', 'teamMine', 'x'), bracket('semi-2', 'y', 'z')];
    const rows = standingsViewOf(ctxOf({ matches, standingsOf: () => standings }), 'pool-a', 1, 'teamMine', 4);
    expect(rows.map((r) => r.qualifies)).toEqual([false, true]);
  });

  it('melhores campanhas: grupo em andamento fala das K melhores campanhas, não dos N primeiros', () => {
    expect(noteOf([groupPending])).toEqual({
      tone: 'neutral',
      text: 'Você está em 2º. Falta 1 partida no grupo — avançam as 4 melhores campanhas entre todos os grupos.',
    });
  });

  it('melhores campanhas: 2º do grupo já no mata-mata avançou, em tom de vitória', () => {
    const note = noteOf([groupDone, bracket('semi-1', 'teamMine', 'x'), bracket('semi-2', 'y', 'z')]);
    expect(note).toEqual({ tone: 'win', text: 'Grupo encerrado em 2º. Você avançou para o mata-mata.' });
  });

  it('melhores campanhas: mata-mata cheio sem a dupla diz quantas campanhas passaram', () => {
    const note = noteOf([groupDone, bracket('semi-1', 'teamRival', 'x'), bracket('semi-2', 'y', 'z')]);
    expect(note).toEqual({ tone: 'neutral', text: 'Grupo encerrado em 2º. Passavam as 4 melhores campanhas entre todos os grupos.' });
  });

  it('melhores campanhas: grupo encerrado com mata-mata ainda vazio não afirma nem nega a vaga', () => {
    const note = noteOf([groupDone, bracket('semi-1', '', ''), bracket('semi-2', '', '')]);
    expect(note).toEqual({ tone: 'neutral', text: 'Grupo encerrado em 2º. A vaga sai da classificação geral entre os grupos.' });
  });
});

/** Vagas extras ("1 por grupo + o melhor 2º", 2 grupos de 3): a 2ª colocada que passou NUNCA
 *  aparece como fora; com outro grupo em andamento, está em disputa. */
describe('vagas extras — standingsViewOf / qualificationNoteOf', () => {
  const played = (id: string, poolId: string, winner: string, loser: string, a: number, b: number) =>
    match({ id, poolId, status: 'completed', teamAId: winner, teamBId: loser, winnerId: winner, sets: [{ a, b }] });
  const category = { qualifiersPerGroup: 2, overallQualifiers: 0, extraQualifiers: 1 };
  // Grupo A: o atleta em 2º com saldo +14 (ou −9 na versão fraca). Grupo B: b2 em 2º com −9.
  const groupA = (mineVsA3: number) => [
    played('a-1', 'pool-a', 'a1', 'teamMine', 21, 19),
    played('a-2', 'pool-a', 'a1', 'a3', 21, 10),
    played('a-3', 'pool-a', 'teamMine', 'a3', 21, mineVsA3),
  ];
  const groupB = [played('b-1', 'pool-b', 'b1', 'b2', 21, 10), played('b-2', 'pool-b', 'b1', 'b3', 21, 12), played('b-3', 'pool-b', 'b2', 'b3', 21, 19)];
  const groupBOpen = [...groupB.slice(0, 2), match({ id: 'b-3', poolId: 'pool-b', teamAId: 'b2', teamBId: 'b3' })];
  const ctxFor = (matches: TournamentMatch[]) => ctxOf({ matches, standingsOf: (poolId) => buildGroupStandings(matches, 'c1', poolId) });
  const noteOf = (matches: TournamentMatch[]) => qualificationNoteOf(ctxFor(matches), 'pool-a', category, 'teamMine');

  it('vagas extras: o 2º que levou a vaga é destacado e avançou, em tom de vitória', () => {
    const matches = [...groupA(5), ...groupB];
    expect(standingsViewOf(ctxFor(matches), 'pool-a', 2, 'teamMine', 0, 1).map((r) => r.qualifies)).toEqual([true, true, false]);
    expect(noteOf(matches)).toEqual({ tone: 'win', text: 'Grupo encerrado em 2º. Você avançou para o mata-mata.' });
  });

  it('vagas extras: o 2º que não levou a vaga fica sem destaque e a nota diz a regra', () => {
    const matches = [...groupA(19), played('b-1', 'pool-b', 'b1', 'b2', 21, 19), groupB[1]!, played('b-3', 'pool-b', 'b2', 'b3', 21, 5)];
    expect(standingsViewOf(ctxFor(matches), 'pool-a', 2, 'teamMine', 0, 1).map((r) => r.qualifies)).toEqual([true, false, false]);
    expect(noteOf(matches)).toEqual({ tone: 'neutral', text: 'Grupo encerrado em 2º. Passavam 1 por grupo e o melhor 2º.' });
  });

  it('vagas extras: com outro grupo em andamento, o 2º está em disputa — nem destaque nem "fora"', () => {
    const matches = [...groupA(5), ...groupBOpen];
    expect(standingsViewOf(ctxFor(matches), 'pool-a', 2, 'teamMine', 0, 1).map((r) => r.qualifies)).toEqual([true, false, false]);
    expect(noteOf(matches)).toEqual({ tone: 'neutral', text: 'Grupo encerrado em 2º. A vaga de melhor 2º sai quando todos os grupos terminarem.' });
  });

  it('vagas extras: grupo em andamento fala da regra das vagas extras', () => {
    const matches = [...groupA(5).slice(0, 2), match({ id: 'a-3', poolId: 'pool-a', teamAId: 'teamMine', teamBId: 'a3' }), ...groupB];
    expect(noteOf(matches)?.text).toBe('Você está em 2º. Falta 1 partida no grupo — avançam 1 por grupo + o melhor 2º.');
  });
});

describe('qualificationNoteOf', () => {
  it('sem grupo ou categoria em foco devolve null', () => {
    expect(qualificationNoteOf(ctxOf({ matches: [] }), '', null, null)).toBeNull();
  });

  it('grupo encerrado e classificado avisa em tom de vitória', () => {
    const standings: GroupStanding[] = [{ teamId: 'teamMine', wins: 2, losses: 0, setsWon: 4, setsLost: 0, gamesWon: 0, gamesLost: 0, points: 6 }];
    const done = match({ id: 'm1', poolId: 'pool-a', status: 'completed', teamAId: 'teamMine', teamBId: 'teamRival', winnerId: 'teamMine' });
    const note = qualificationNoteOf(ctxOf({ matches: [done], standingsOf: () => standings }), 'pool-a', { qualifiersPerGroup: 1 }, 'teamMine');
    expect(note).toEqual({ tone: 'win', text: 'Grupo encerrado em 1º. Você avançou para o mata-mata.' });
  });

  it('grupo encerrado sem classificar avisa quantos passaram, em tom neutro', () => {
    const standings: GroupStanding[] = [
      { teamId: 'teamRival', wins: 2, losses: 0, setsWon: 4, setsLost: 0, gamesWon: 0, gamesLost: 0, points: 6 },
      { teamId: 'teamMine', wins: 0, losses: 2, setsWon: 0, setsLost: 4, gamesWon: 0, gamesLost: 0, points: 0 },
    ];
    const done = match({ id: 'm1', poolId: 'pool-a', status: 'completed', teamAId: 'teamMine', teamBId: 'teamRival', winnerId: 'teamRival' });
    const note = qualificationNoteOf(ctxOf({ matches: [done], standingsOf: () => standings }), 'pool-a', { qualifiersPerGroup: 1 }, 'teamMine');
    expect(note).toEqual({ tone: 'neutral', text: 'Grupo encerrado em 2º. Passavam os 1 primeiros.' });
  });

  it('grupo em andamento avisa quantas partidas faltam', () => {
    const standings: GroupStanding[] = [{ teamId: 'teamMine', wins: 1, losses: 0, setsWon: 2, setsLost: 0, gamesWon: 0, gamesLost: 0, points: 3 }];
    const pending = match({ id: 'm1', poolId: 'pool-a', status: 'Scheduled', teamAId: 'teamMine', teamBId: 'teamRival' });
    const note = qualificationNoteOf(ctxOf({ matches: [pending], standingsOf: () => standings }), 'pool-a', { qualifiersPerGroup: 2 }, 'teamMine');
    expect(note?.tone).toBe('neutral');
    expect(note?.text).toContain('Falta 1 partida no grupo');
  });
});

describe('focusViewContextOf', () => {
  /**
   * O ctx recebia `store.matches()` — o TORNEIO INTEIRO — e todas as derivações por grupo daqui
   * filtram por `poolId`, que só é único dentro da categoria: com um "Grupo A" em cada categoria,
   * o grupo de 4 duplas do atleta aparecia com 8 na seção Grupo do Focus.
   */
  it('entrega só as partidas da categoria em foco e leva a categoria na classificação', () => {
    const mine = match({ id: 'm1', categoryId: 'c1', poolId: 'A' });
    const otherCategory = match({ id: 'm2', categoryId: 'c2', poolId: 'A' });
    const standingsAsked: string[] = [];
    const store = {
      focusCategoryId: () => 'c1',
      matches: () => [mine, otherCategory],
      matchesOfCategory: (categoryId: string) => [mine, otherCategory].filter((m) => m.categoryId === categoryId),
      myTeamIds: () => new Set<string>(),
      duoNameOf: () => 'Dupla',
      duoPlayersOf: () => [],
      isMyTeam: () => false,
      standingsOf: (categoryId: string, poolId: string) => {
        standingsAsked.push(`${categoryId}/${poolId}`);
        return [] as GroupStanding[];
      },
      nextMatch: () => null,
    } as unknown as TournamentLiveStore;

    const ctx = focusViewContextOf(store);
    ctx.standingsOf('A');

    expect(ctx.matches.map((m) => m.id)).toEqual(['m1']);
    expect(standingsAsked).toEqual(['c1/A']);
  });
});
