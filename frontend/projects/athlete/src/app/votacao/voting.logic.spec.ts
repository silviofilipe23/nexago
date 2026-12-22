import {
  candidateRowState,
  votingBallotView,
  votingErrorMessage,
  votingScreenState,
  votingStandingsFromRaw,
  votingConfigFromRaw,
  viewerTeamMateUids,
  type VotingStandings,
} from './voting.logic';

function standings(phase: string, extra: Record<string, unknown> = {}): VotingStandings {
  const s = votingStandingsFromRaw({
    tournamentId: 't1',
    categoryId: 'c1',
    phase,
    awardLabel: 'Melhor jogador da competição',
    prizeText: 'Raquete',
    candidateCount: 3,
    candidates: [
      { uid: 'a', teamId: 't-ab', name: 'Ana', photoUrl: null, teamLabel: 'Ana / Bia' },
      { uid: 'b', teamId: 't-ab', name: 'Bia', photoUrl: 'x', teamLabel: 'Ana / Bia' },
      { uid: 'c', teamId: 't-cd', name: 'Cris', photoUrl: null, teamLabel: 'Cris / Dani' },
    ],
    ...extra,
  });
  return s as VotingStandings;
}

const UIDS = ['a', 'b', 'c'];
const base = { signedIn: true, myBallot: null, candidateUids: UIDS };

describe('votingStandingsFromRaw', () => {
  it('returns null for non-objects and falls back to waiting on unknown phase', () => {
    expect(votingStandingsFromRaw(null)).toBeNull();
    expect(votingStandingsFromRaw({ phase: 'zzz' })?.phase).toBe('waiting');
  });

  it('tolerates a minimal cancelled doc', () => {
    const s = votingStandingsFromRaw({ tournamentId: 't', categoryId: 'c', phase: 'cancelled', awardLabel: 'X', prizeText: '' })!;
    expect(s.candidates).toEqual([]);
    expect(s.voterCount).toBeNull();
    expect(s.winners).toEqual([]);
  });

  it('reads open leaders and announced fields', () => {
    const open = standings('open', { voterCount: 7, leaders: [{ uid: 'a', name: 'Ana', pct: 60 }], othersCount: 2, othersPct: 40 });
    expect(open.voterCount).toBe(7);
    expect(open.leaders[0].pct).toBe(60);
    const done = standings('announced', {
      winners: [{ uid: 'a', name: 'Ana', teamLabel: 'x', pct: 50 }],
      sharedPrize: true,
      finalRows: [{ uid: '', name: 'Outros 2', pct: 10 }],
      athleteVoters: 4,
      athleteTotal: 8,
      publicVoters: 3,
    });
    expect(done.sharedPrize).toBe(true);
    expect(done.finalRows[0].uid).toBe('');
    expect(done.publicVoters).toBe(3);
  });
});

describe('votingConfigFromRaw', () => {
  it('parses categories and null on bad input', () => {
    expect(votingConfigFromRaw(undefined)).toBeNull();
    const c = votingConfigFromRaw({ enabled: true, awardName: 'A', categories: { c1: { enabled: true, prizeText: 'p', customAwardName: ' ' } } })!;
    expect(c.categories['c1']).toEqual({ enabled: true, prizeText: 'p', customAwardName: null });
  });
});

describe('votingScreenState', () => {
  it('is unavailable without standings, tournament, or in waiting/cancelled', () => {
    expect(votingScreenState({ ...base, standings: null })).toBe('unavailable');
    expect(votingScreenState({ ...base, standings: standings('open'), tournamentFound: false })).toBe('unavailable');
    expect(votingScreenState({ ...base, standings: standings('waiting') })).toBe('unavailable');
    expect(votingScreenState({ ...base, standings: standings('cancelled') })).toBe('unavailable');
  });

  it('asks for login when signed out in open', () => {
    expect(votingScreenState({ ...base, signedIn: false, standings: standings('open') })).toBe('login');
  });

  it('chooses without a vote or when the voted uid is no longer a candidate', () => {
    expect(votingScreenState({ ...base, standings: standings('open') })).toBe('choose');
    expect(
      votingScreenState({ ...base, standings: standings('open'), myBallot: { candidateUid: 'gone', weight: 1 } }),
    ).toBe('choose');
  });

  it('is voted with a valid counted vote in open', () => {
    expect(
      votingScreenState({ ...base, standings: standings('open'), myBallot: { candidateUid: 'c', weight: 3, pendingPhone: false } }),
    ).toBe('voted');
  });

  it('keeps a pending-phone ballot in choose (RC1)', () => {
    expect(
      votingScreenState({ ...base, standings: standings('open'), myBallot: { candidateUid: 'c', weight: 1, pendingPhone: true } }),
    ).toBe('choose');
  });

  it('final stretch (RC5): login when signed out, always final_stretch when signed in', () => {
    expect(votingScreenState({ ...base, signedIn: false, standings: standings('final_stretch') })).toBe('login');
    expect(votingScreenState({ ...base, standings: standings('final_stretch') })).toBe('final_stretch');
    expect(
      votingScreenState({ ...base, standings: standings('final_stretch'), myBallot: { candidateUid: 'a', weight: 1 } }),
    ).toBe('final_stretch');
  });

  it('closed → closed_waiting and announced → result, even signed out', () => {
    expect(votingScreenState({ ...base, signedIn: false, standings: standings('closed') })).toBe('closed_waiting');
    expect(votingScreenState({ ...base, signedIn: false, standings: standings('announced') })).toBe('result');
  });
});

describe('votingBallotView', () => {
  it('exposes preselection and pending flag only for a current candidate', () => {
    expect(votingBallotView(null, UIDS)).toEqual({ preselectedUid: null, pending: false, voted: false });
    expect(votingBallotView({ candidateUid: 'gone', weight: 1 }, UIDS)).toEqual({ preselectedUid: null, pending: false, voted: false });
    expect(votingBallotView({ candidateUid: 'b', weight: 1, pendingPhone: true }, UIDS)).toEqual({
      preselectedUid: 'b',
      pending: true,
      voted: false,
    });
    expect(votingBallotView({ candidateUid: 'b', weight: 3 }, UIDS)).toEqual({ preselectedUid: 'b', pending: false, voted: true });
  });
});

describe('viewerTeamMateUids / candidateRowState', () => {
  const cands = standings('open').candidates;
  it('finds the partner(s) sharing the viewer teamId, excluding the viewer', () => {
    expect(viewerTeamMateUids('a', cands)).toEqual(['b']);
    expect(viewerTeamMateUids('c', cands)).toEqual([]);
    expect(viewerTeamMateUids('zzz', cands)).toEqual([]);
    expect(viewerTeamMateUids(null, cands)).toEqual([]);
  });

  it('classifies rows', () => {
    expect(candidateRowState('a', ['b'], 'a')).toBe('self');
    expect(candidateRowState('a', ['b'], 'b')).toBe('teammate');
    expect(candidateRowState('a', ['b'], 'c')).toBe('enabled');
    expect(candidateRowState(null, [], 'a')).toBe('enabled');
  });
});

describe('votingErrorMessage', () => {
  const err = (reason: string, code = 'functions/failed-precondition') => ({ code, details: { reason } });
  it('maps the server reasons', () => {
    expect(votingErrorMessage(err('voting_closed'), 'f')).toBe('A votação já fechou.');
    expect(votingErrorMessage(err('self_vote'), 'f')).toBe('Não dá para votar em si mesmo.');
    expect(votingErrorMessage(err('teammate_vote'), 'f')).toBe('Não dá para votar no parceiro.');
    expect(votingErrorMessage(err('phone_taken'), 'f')).toBe('Este celular já votou nesta categoria.');
    expect(votingErrorMessage(err('not_candidate'), 'f')).toBe('Esse atleta não está mais na categoria.');
    expect(votingErrorMessage(err('voting_disabled'), 'f')).toBe('Esta votação não está disponível.');
  });

  it('reads reason from customData and nested details shapes', () => {
    expect(votingErrorMessage({ customData: { details: { reason: 'self_vote' } } }, 'f')).toBe('Não dá para votar em si mesmo.');
    expect(votingErrorMessage({ details: { details: { reason: 'voting_closed' } } }, 'f')).toBe('A votação já fechou.');
    expect(votingErrorMessage({ details: 'phone_taken' }, 'f')).toBe('Este celular já votou nesta categoria.');
  });

  it('maps unavailable to a retry message and falls back otherwise', () => {
    expect(votingErrorMessage({ code: 'functions/unavailable' }, 'f')).toMatch(/tente de novo/i);
    expect(votingErrorMessage(err('flag_off'), 'fallback')).toBe('fallback');
    expect(votingErrorMessage(new Error('x'), 'fallback')).toBe('fallback');
    expect(votingErrorMessage(null, 'fallback')).toBe('fallback');
  });
});
