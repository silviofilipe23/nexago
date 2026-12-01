import { planQualify, qualifyClassified, type QualifyMatchLite } from './qualify-plan';

describe('planQualify', () => {
  it('8 duplas, 4 vagas: uma rodada, sem folgas, 4 jogos', () => {
    expect(planQualify(8, 4)).toEqual({ sections: 4, rounds: 1, byes: 0, matches: 4 });
  });

  it('9 duplas, 4 vagas: duas rodadas, 7 folgas, 5 jogos', () => {
    expect(planQualify(9, 4)).toEqual({ sections: 4, rounds: 2, byes: 7, matches: 5 });
  });

  it('6 duplas, 4 vagas: uma rodada, 2 folgas, 2 jogos', () => {
    expect(planQualify(6, 4)).toEqual({ sections: 4, rounds: 1, byes: 2, matches: 2 });
  });

  it('vagas para todos os inscritos: sem qualify', () => {
    expect(planQualify(4, 4)).toBeNull();
    expect(planQualify(2, 4)).toBeNull();
  });

  it('vagas inválidas: sem plano', () => {
    expect(planQualify(8, 0)).toBeNull();
  });
});

describe('qualifyClassified', () => {
  const m = (o: Partial<QualifyMatchLite>): QualifyMatchLite => ({
    roundNumber: 1,
    status: 'completed',
    winnerTeamId: 'w',
    ...o,
  });

  it('última rodada decidida: vencedores mais quem passou direto', () => {
    const r = qualifyClassified(
      [m({ roundNumber: 1, winnerTeamId: 'x' }), m({ roundNumber: 2, winnerTeamId: 'a' }), m({ roundNumber: 2, winnerTeamId: 'b' })],
      ['d'],
    );
    expect(r).toEqual({ decided: true, teamIds: ['a', 'b', 'd'] });
  });

  it('jogo da última rodada em aberto: ainda não decidido, mostra quem já passou', () => {
    const r = qualifyClassified(
      [m({ roundNumber: 2, winnerTeamId: 'a' }), m({ roundNumber: 2, status: 'scheduled', winnerTeamId: '' })],
      [],
    );
    expect(r).toEqual({ decided: false, teamIds: ['a'] });
  });

  it('jogo cancelado não segura a decisão', () => {
    const r = qualifyClassified([m({ winnerTeamId: 'a' }), m({ status: 'canceled', winnerTeamId: '' })], []);
    expect(r.decided).toBeTrue();
  });

  it('sem partidas nem diretos: nada decidido', () => {
    expect(qualifyClassified([], [])).toEqual({ decided: false, teamIds: [] });
  });
});
