import { rawMatchFromDoc } from './matches-repository';

describe('rawMatchFromDoc · qualify', () => {
  it('partida do qualify: rótulo "Qualify · Rodada N" e flag ligada', () => {
    const r = rawMatchFromDoc('m1', { tournamentId: 't1', matchType: 'knockout', round: 2, qualify: true });
    expect(r.round).toBe('Qualify · Rodada 2');
    expect(r.qualify).toBeTrue();
  });

  it('a mesma partida sem qualify segue "Rodada N"', () => {
    const r = rawMatchFromDoc('m1', { tournamentId: 't1', matchType: 'knockout', round: 2 });
    expect(r.round).toBe('Rodada 2');
    expect(r.qualify).toBeFalse();
  });
});
