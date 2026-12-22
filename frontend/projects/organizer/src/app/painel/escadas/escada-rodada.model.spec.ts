import { type ScoringProfile } from '@nexago/sports';
import {
  closeRoundMessage,
  draftFromGame,
  filterCounts,
  filterGroups,
  formatDateTime,
  groupSituation,
  moveInOrder,
  parseGameDraft,
  parseLadderGroup,
  parseLadderRound,
  reminderState,
  resultPayload,
  roundSummary,
  scheduleLine,
  standingsPreview,
  type GameDraft,
  type LadderGroup,
} from './escada-rodada.model';

/** Padel do catálogo com set único, como o servidor grava na criação do ranking. */
const PADEL: ScoringProfile = {
  kind: 'sets_games',
  bestOf: 1,
  gamesPerSet: 6,
  winByGames: 2,
  tiebreakAtGames: 6,
  tiebreakTo: 7,
  noAd: true,
  decidingSet: 'full',
  superTiebreakTo: 10,
};

const ts = (ms: number) => ({ toMillis: () => ms });

/** Grupo de 4 com o rodízio do servidor: (p1+p4 × p2+p3), (p1+p2 × p3+p4), (p1+p3 × p2+p4). */
function group(patch: Record<string, unknown> = {}): LadderGroup {
  return parseLadderGroup('1_masculino_1', {
    round: 1,
    divisionId: 'masculino',
    index: 1,
    athleteIds: ['p1', 'p2', 'p3', 'p4'],
    athletes: ['p1', 'p2', 'p3', 'p4'].map((uid) => ({ uid, name: uid.toUpperCase(), category: 'A' })),
    responsibleId: 'p4',
    games: [
      { sideA: ['p1', 'p4'], sideB: ['p2', 'p3'], sets: [] },
      { sideA: ['p1', 'p2'], sideB: ['p3', 'p4'], sets: [] },
      { sideA: ['p1', 'p3'], sideB: ['p2', 'p4'], sets: [] },
    ],
    proposals: [],
    walkovers: [],
    resultStatus: 'none',
    status: 'open',
    ...patch,
  });
}

function withScores(scores: [number, number][], patch: Record<string, unknown> = {}): LadderGroup {
  const base = group();
  return group({
    games: base.games.map((g, i) => ({ sideA: g.sideA, sideB: g.sideB, sets: [{ a: scores[i]![0], b: scores[i]![1] }] })),
    resultStatus: 'confirmed',
    ...patch,
  });
}

function draft(patch: Partial<GameDraft>): GameDraft {
  return { a: '', b: '', tbA: '', tbB: '', interrupted: false, ...patch };
}

describe('escada-rodada.model · leitura', () => {
  it('lê W.O. gravado em lista, data fixada e horários do Firestore', () => {
    const g = group({
      walkovers: [{ uid: 'p4', reason: 'no_proposal' }],
      proposals: [{ id: 'x', by: 'p4', startsAt: ts(1_000), place: 'Arena', answers: { p1: 'yes' } }],
      fixed: { proposalId: 'x', by: 'first' },
      reportedAt: ts(5_000),
    });
    expect(g.walkovers).toEqual({ p4: 'no_proposal' });
    expect(g.proposals[0]!.startsAtMs).toBe(1_000);
    expect(g.fixed).toEqual({ proposalId: 'x', by: 'first' });
    expect(g.reportedAtMs).toBe(5_000);
  });

  it('lê a rodada com os ociosos por divisão', () => {
    const r = parseLadderRound('3', { round: 3, startDate: '2027-03-15', status: 'closing', idle: { masculino: ['z'] } });
    expect(r.round).toBe(3);
    expect(r.status).toBe('closing');
    expect(r.idle['masculino']).toEqual(['z']);
  });
});

describe('escada-rodada.model · situação do grupo', () => {
  it('W.O. vem antes do placar; contestado é pendência', () => {
    expect(groupSituation(group({ walkovers: [{ uid: 'p2', reason: 'organizer' }], resultStatus: 'contested' })).key).toBe('walkover');
    const contested = groupSituation(group({ resultStatus: 'contested' }));
    expect(contested.key).toBe('contested');
    expect(contested.pending).toBeTrue();
  });

  it('sem placar: data marcada, datas propostas ou nenhuma proposta', () => {
    const proposals = [{ id: 'x', by: 'p4', startsAt: ts(0), place: '', answers: {} }];
    expect(groupSituation(group({ proposals, fixed: { proposalId: 'x', by: 'consensus' } })).key).toBe('scheduled');
    expect(groupSituation(group({ proposals })).key).toBe('proposed');
    expect(groupSituation(group()).key).toBe('no_proposal');
    expect(scheduleLine(group())).toBe('P4 ainda não propôs data');
    expect(scheduleLine(group({ walkovers: [{ uid: 'p4', reason: 'no_proposal' }] }))).toBe(
      'W.O. de P4: não propôs data no prazo',
    );
    expect(scheduleLine(group({ resultStatus: 'reported' }))).toBe('');
  });

  it('grupo fechado mostra o desfecho gravado pelo servidor', () => {
    expect(groupSituation(group({ status: 'closed', outcome: 'not_played' })).label).toBe('Não jogado');
    expect(groupSituation(group({ status: 'closed', outcome: 'played', closedWithDispute: true })).label).toBe(
      'Fechado com contestação',
    );
  });

  it('resume e filtra a rodada', () => {
    const groups = [
      group(),
      group({ resultStatus: 'contested' }),
      group({ walkovers: [{ uid: 'p1', reason: 'no_answer' }] }),
      withScores([
        [6, 4],
        [6, 2],
        [7, 5],
      ]),
    ];
    expect(roundSummary(groups)).toEqual(
      jasmine.objectContaining({ groups: 4, contested: 1, walkover: 1, confirmed: 1, unscheduled: 1 }),
    );
    expect(filterGroups(groups, 'pending').length).toBe(2);
    expect(filterGroups(groups, 'walkover').length).toBe(1);
  });

  it('a contagem de cada filtro bate com o que ele mostra', () => {
    const groups = [
      group(),
      group({ resultStatus: 'contested' }),
      group({ walkovers: [{ uid: 'p4', reason: 'no_proposal' }] }),
      withScores([[6, 4], [6, 3], [6, 2]]),
    ];
    expect(filterCounts(groups)).toEqual({ all: 4, pending: 2, contested: 1, walkover: 1 });
    expect(filterCounts([])).toEqual({ all: 0, pending: 0, contested: 0, walkover: 0 });
  });

  it('a confirmação do fechamento conta o que muda', () => {
    const msg = closeRoundMessage([group(), group({ resultStatus: 'contested' }), group({ walkovers: [{ uid: 'p1', reason: 'organizer' }] })], false);
    expect(msg).toContain('1 grupo(s) sem placar ficam como não jogados');
    expect(msg).toContain('1 contestação(ões) sem resposta: vale o placar lançado');
    expect(msg).toContain('1 grupo(s) com W.O.');
    expect(msg).toContain('próxima rodada é publicada');
    expect(closeRoundMessage([], true)).toContain('o ranking encerra');
  });
});

describe('escada-rodada.model · cobrar a data', () => {
  const HOUR = 60 * 60 * 1000;
  const now = Date.UTC(2027, 0, 8, 15);
  const state = (g: LadderGroup, todayKey = '2027-01-08') => reminderState(g, '2027-01-08', todayKey, now);

  it('só cobra grupo sem proposta, até o último dia para propor', () => {
    expect(state(group())).toEqual({ kind: 'available' });
    expect(state(group(), '2027-01-09')).toEqual({ kind: 'none' });
    expect(state(group({ proposals: [{ id: 'x', by: 'p4', startsAt: ts(now), place: '', answers: {} }] }))).toEqual({ kind: 'none' });
    expect(state(group({ walkovers: [{ uid: 'p4', reason: 'organizer' }] }))).toEqual({ kind: 'none' });
    expect(state(group({ status: 'closed', outcome: 'not_played' }))).toEqual({ kind: 'none' });
  });

  it('espera 24h depois do último lembrete', () => {
    const sentAtMs = now - 24 * HOUR + 1;
    expect(state(group({ schedulerRemindedAt: ts(sentAtMs) }))).toEqual({ kind: 'cooldown', sentAtMs });
    expect(state(group({ schedulerRemindedAt: ts(now - 24 * HOUR) }))).toEqual({ kind: 'available' });
  });
});

describe('escada-rodada.model · classificação prévia', () => {
  it('ordena por vitórias e saldo, com o deslocamento do grupo de 4', () => {
    // O lado A vence os 3: p1 3 vitórias (+10); p2, p4 e p3 1 vitória com saldo 0, -4 e -6.
    const g = withScores([
      [6, 3],
      [6, 1],
      [6, 4],
    ]);
    const preview = standingsPreview(g, PADEL);
    expect(preview.source).toBe('computed');
    expect(preview.rows.map((r) => r.uid)).toEqual(['p1', 'p2', 'p4', 'p3']);
    expect(preview.rows.map((r) => r.delta)).toEqual([-2, -1, 1, 2]);
    expect(preview.rows[0]!.wins).toBe(3);
  });

  it('empate em vitórias e saldo: desempate registrado, senão a posição de início', () => {
    // Todos os jogos 6×4 para o lado A: p1 faz 3 vitórias; p2, p3 e p4 ficam com 1 vitória e saldo -2.
    const g = withScores([
      [6, 4],
      [6, 4],
      [6, 4],
    ]);
    const plain = standingsPreview(g, PADEL);
    expect(plain.rows[0]!.uid).toBe('p1');
    expect(plain.unresolvedTies.length).toBe(1);
    const withTiebreak = standingsPreview({ ...g, tiebreak: ['p4', 'p3', 'p2'] }, PADEL);
    expect(withTiebreak.rows.map((r) => r.uid)).toEqual(['p1', 'p4', 'p3', 'p2']);
    expect(withTiebreak.unresolvedTies).toEqual([]);
  });

  it('ordem manual vence o placar', () => {
    const g = withScores(
      [
        [6, 3],
        [6, 1],
        [6, 4],
      ],
      { manualOrder: ['p3', 'p1', 'p2', 'p4'] },
    );
    const preview = standingsPreview(g, PADEL);
    expect(preview.source).toBe('manual');
    expect(preview.rows.map((r) => r.uid)).toEqual(['p3', 'p1', 'p2', 'p4']);
  });

  it('com W.O. ninguém joga: quem levou desce 2 e os outros ficam', () => {
    const preview = standingsPreview(group({ walkovers: [{ uid: 'p2', reason: 'no_answer' }] }), PADEL);
    expect(preview.source).toBe('walkover');
    expect(preview.rows.map((r) => r.delta)).toEqual([0, 2, 0, 0]);
  });

  it('sem placar: não jogado, todos ficam', () => {
    expect(standingsPreview(group(), PADEL).rows.every((r) => r.delta === 0)).toBeTrue();
  });

  it('jogo interrompido empatado não dá vitória, mas os games contam', () => {
    const base = withScores([
      [6, 3],
      [6, 1],
      [6, 4],
    ]);
    const g = { ...base, games: base.games.map((x, i) => (i === 2 ? { ...x, sets: [{ a: 3, b: 3 }], interrupted: true } : x)) };
    const p1 = standingsPreview(g, PADEL).rows.find((r) => r.uid === 'p1')!;
    expect(p1.wins).toBe(2);
    expect(p1.balance).toBe(3 + 5 + 0);
  });
});

describe('escada-rodada.model · placar digitado', () => {
  it('aceita 6×4 e 7×5, recusa 6×5', () => {
    expect(parseGameDraft(draft({ a: '6', b: '4' }), PADEL).error).toBeNull();
    expect(parseGameDraft(draft({ a: '7', b: '5' }), PADEL).error).toBeNull();
    expect(parseGameDraft(draft({ a: '6', b: '5' }), PADEL).error).not.toBeNull();
  });

  it('7×6 pede o tie-break até 7', () => {
    expect(parseGameDraft(draft({ a: '7', b: '6' }), PADEL).error).toBe('Informe os pontos do tie-break.');
    const ok = parseGameDraft(draft({ a: '7', b: '6', tbA: '7', tbB: '5' }), PADEL);
    expect(ok.error).toBeNull();
    expect(ok.sets).toEqual([{ a: 7, b: 6, tb: { a: 7, b: 5 } }]);
  });

  it('interrompido aceita o placar parcial, inclusive empatado', () => {
    const r = parseGameDraft(draft({ a: '3', b: '3', interrupted: true }), PADEL);
    expect(r.error).toBeNull();
    expect(r.interrupted).toBeTrue();
    expect(parseGameDraft(draft({ a: '9', b: '3', interrupted: true }), PADEL).error).not.toBeNull();
  });

  it('o payload aponta o jogo com erro e volta ao formulário a partir do gravado', () => {
    expect(resultPayload([draft({ a: '6', b: '4' }), draft({})], PADEL).error).toBe(
      'Jogo 2: Informe os games das duas duplas.',
    );
    const g = withScores([
      [6, 4],
      [6, 2],
      [7, 5],
    ]);
    expect(draftFromGame(g.games[2]!)).toEqual(draft({ a: '7', b: '5' }));
  });

  it('move na ordem manual sem mexer na lista original', () => {
    const order = ['a', 'b', 'c'];
    expect(moveInOrder(order, 'b', -1)).toEqual(['b', 'a', 'c']);
    expect(moveInOrder(order, 'a', -1)).toEqual(['a', 'b', 'c']);
    expect(order).toEqual(['a', 'b', 'c']);
  });

  it('mostra data e hora no horário de Brasília', () => {
    // 2027-02-06 22:00 UTC = sáb, 06/02 às 19:00 em São Paulo (UTC-3).
    expect(formatDateTime(Date.UTC(2027, 1, 6, 22, 0))).toBe('sáb, 06/02 às 19:00');
  });
});
