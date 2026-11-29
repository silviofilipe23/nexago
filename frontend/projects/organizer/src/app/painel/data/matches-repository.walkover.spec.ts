import { rawMatchFromDoc } from './matches-repository';

describe('rawMatchFromDoc · W.O.', () => {
  it('marca a partida encerrada por W.O. (qualquer lado)', () => {
    expect(rawMatchFromDoc('m1', { tournamentId: 't1', resultA: 'W.O.', resultB: '0' }).walkover).toBeTrue();
    expect(rawMatchFromDoc('m1', { tournamentId: 't1', resultA: '0', resultB: 'W.O.' }).walkover).toBeTrue();
  });

  it('placar de verdade, ou sem resultado, não é W.O.', () => {
    expect(rawMatchFromDoc('m1', { tournamentId: 't1', resultA: '2', resultB: '1' }).walkover).toBeFalse();
    expect(rawMatchFromDoc('m1', { tournamentId: 't1' }).walkover).toBeFalse();
  });
});
