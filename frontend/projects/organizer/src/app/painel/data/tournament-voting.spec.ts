import {
  votingConfigFromRaw,
  votingLink,
  votingStandingsFromRaw,
  votingTallyFromRaw,
} from './tournament-voting';

const candidate = { uid: 'u1', teamId: 't1', name: 'Ana', photoUrl: null, teamLabel: 'dupla com Bia' };

describe('votingStandingsFromRaw', () => {
  it('reads an open doc with leaders and voterCount', () => {
    const s = votingStandingsFromRaw({
      tournamentId: 't1',
      categoryId: 'c1',
      phase: 'open',
      awardLabel: 'Melhor jogador da competição',
      prizeText: 'Raquete',
      candidateCount: 1,
      candidates: [candidate],
      voterCount: 7,
      leaders: [{ uid: 'u1', name: 'Ana', photoUrl: 'p.jpg', teamLabel: 'dupla com Bia', pct: 60 }],
      othersCount: 2,
      othersPct: 40,
    })!;
    expect(s.phase).toBe('open');
    expect(s.voterCount).toBe(7);
    expect(s.leaders[0].photoUrl).toBe('p.jpg');
    expect(s.othersPct).toBe(40);
    expect(s.candidates[0].teamId).toBe('t1');
  });

  it('reads an announced doc (winners, finalRows, voters) with no leaders', () => {
    const s = votingStandingsFromRaw({
      phase: 'announced',
      sharedPrize: true,
      winners: [{ uid: 'u1', name: 'Ana', photoUrl: null, teamLabel: '', pct: 50 }],
      finalRows: [
        { uid: 'u1', name: 'Ana', pct: 50 },
        { uid: '', name: 'Outros 3', pct: 10 },
      ],
      athleteVoters: 4,
      athleteTotal: 8,
      publicVoters: 12,
    })!;
    expect(s.sharedPrize).toBe(true);
    expect(s.winners.length).toBe(1);
    expect(s.finalRows[1].uid).toBe('');
    expect(s.leaders).toEqual([]);
    expect(s.voterCount).toBeNull();
    expect(s.athleteTotal).toBe(8);
  });

  it('reads a minimal cancelled doc', () => {
    const s = votingStandingsFromRaw({ tournamentId: 't1', categoryId: 'c1', phase: 'cancelled' })!;
    expect(s.phase).toBe('cancelled');
    expect(s.candidates).toEqual([]);
    expect(s.candidateCount).toBe(0);
    expect(s.winners).toEqual([]);
  });

  it('returns null for an absent doc and waiting for an unknown phase', () => {
    expect(votingStandingsFromRaw(null)).toBeNull();
    expect(votingStandingsFromRaw(undefined)).toBeNull();
    expect(votingStandingsFromRaw({ phase: 'banana' })!.phase).toBe('waiting');
  });

  it('defaults absent leaders to []', () => {
    expect(votingStandingsFromRaw({ phase: 'final_stretch' })!.leaders).toEqual([]);
  });
});

describe('votingConfigFromRaw', () => {
  it('reads categories and normalizes the custom award name', () => {
    const c = votingConfigFromRaw({
      enabled: true,
      awardName: 'Craque',
      categories: {
        c1: { enabled: true, prizeText: 'Troféu', customAwardName: '  ' },
        c2: { enabled: false },
      },
    })!;
    expect(c.enabled).toBe(true);
    expect(c.categories['c1'].customAwardName).toBeNull();
    expect(c.categories['c2']).toEqual({ enabled: false, prizeText: '', customAwardName: null });
  });

  it('returns null when the doc is absent', () => {
    expect(votingConfigFromRaw(null)).toBeNull();
  });
});

describe('votingTallyFromRaw', () => {
  it('reads rows and totals', () => {
    const t = votingTallyFromRaw({
      rows: [{ uid: 'u1', name: 'Ana', teamLabel: '', placement: 1, points: 9, athleteVotes: 2, publicVotes: 3, pct: 55 }],
      totalPoints: 9,
      athleteVoters: 2,
      athleteTotal: 8,
      publicVoters: 3,
      newAccountVoters: 1,
      winnerUids: ['u1'],
      sharedPrize: false,
      closedBy: 'deadline',
    })!;
    expect(t.rows[0].points).toBe(9);
    expect(t.winnerUids).toEqual(['u1']);
    expect(t.closedBy).toBe('deadline');
  });

  it('returns null when absent and tolerates a bare doc', () => {
    expect(votingTallyFromRaw(null)).toBeNull();
    const t = votingTallyFromRaw({})!;
    expect(t.rows).toEqual([]);
    expect(t.closedBy).toBeNull();
  });
});

describe('votingLink', () => {
  it('joins the portal URL without a double slash', () => {
    expect(votingLink('https://atleta.nexago.com.br/', 't1', 'c1')).toBe('https://atleta.nexago.com.br/votacao/t1/c1');
    expect(votingLink('https://atleta.nexago.com.br', 't1', 'c1')).toBe('https://atleta.nexago.com.br/votacao/t1/c1');
  });
});

describe('voting timestamps (RB3)', () => {
  it('reads Timestamp-like, {seconds,nanoseconds} and number; anything else is null', () => {
    const s = votingStandingsFromRaw({
      phase: 'announced',
      openedAt: { toMillis: () => 1000 },
      closedAt: { seconds: 2, nanoseconds: 500000000 },
      announcedAt: 3000,
    })!;
    expect(s.openedAtMs).toBe(1000);
    expect(s.closedAtMs).toBe(2500);
    expect(s.announcedAtMs).toBe(3000);
    const n = votingStandingsFromRaw({ phase: 'open', openedAt: 'x', closedAt: null })!;
    expect(n.openedAtMs).toBeNull();
    expect(n.closedAtMs).toBeNull();
    expect(n.announcedAtMs).toBeNull();
  });

  it('tally exposes closedAtMs and updatedAtMs', () => {
    const t = votingTallyFromRaw({ closedAt: { seconds: 1, nanoseconds: 0 }, updatedAt: 5 })!;
    expect(t.closedAtMs).toBe(1000);
    expect(t.updatedAtMs).toBe(5);
    expect(votingTallyFromRaw({})!.closedAtMs).toBeNull();
  });
});
