import { buildBracketColumns, matchFromDoc } from './matches-repository';

function qualifyDoc(over: Record<string, unknown> = {}) {
  return { tournamentId: 't', categoryId: 'c', matchType: 'knockout', round: 1, qualify: true, ...over };
}

describe('matchFromDoc · qualify', () => {
  it('lê qualify === true do doc; ausente vira false', () => {
    expect(matchFromDoc('a', qualifyDoc()).qualify).toBeTrue();
    expect(matchFromDoc('b', qualifyDoc({ qualify: undefined })).qualify).toBeFalse();
    expect(matchFromDoc('c', qualifyDoc({ qualify: 'true' })).qualify).toBeFalse();
  });
});

describe('buildBracketColumns · qualify', () => {
  it('cabeçalho da coluna do qualify é "Qualify · Rodada N"', () => {
    const matches = [1, 2, 3, 4].map((n) => matchFromDoc(`m${n}`, qualifyDoc({ matchNumber: n })));
    expect(buildBracketColumns(matches)[0]!.label).toBe('Qualify · Rodada 1');
  });

  it('sem qualify o cabeçalho segue pelo tamanho da rodada', () => {
    const matches = [1, 2, 3, 4].map((n) => matchFromDoc(`m${n}`, qualifyDoc({ matchNumber: n, qualify: undefined })));
    expect(buildBracketColumns(matches)[0]!.label).toBe('QUARTAS');
  });
});
