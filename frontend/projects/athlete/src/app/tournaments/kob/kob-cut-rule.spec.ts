import { kobCutChanceOf, kobCutRuleText } from './kob-cut-rule';

const text = (cutSize: number, groupCount: number, isDecisive = false, gender: 'female' | 'male' = 'female') =>
  kobCutRuleText(gender, { stage: 1, cutSize, groupCount }, isDecisive);

describe('kobCutRuleText', () => {
  it('grupo único', () => {
    expect(text(4, 1)).toBe('As 4 primeiras passam para a segunda fase.');
    expect(text(2, 1, true, 'male')).toBe('Os 2 primeiros vão à final.');
  });

  it('vários grupos: vagas iguais, vagas extras e só os melhores 1ºs', () => {
    expect(text(6, 3)).toBe('As 2 primeiras de cada grupo passam para a segunda fase.');
    expect(text(6, 4)).toBe('A 1ª de cada grupo e as 2 melhores 2ªs passam para a segunda fase.');
    expect(text(5, 2, false, 'male')).toBe('Os 2 primeiros de cada grupo e o melhor 3º passam para a segunda fase.');
    expect(text(2, 2, true, 'male')).toBe('O 1º de cada grupo vai à final.');
    expect(text(2, 3, true)).toBe('As 2 melhores 1ªs colocadas entre os grupos vão à final.');
    expect(text(2, 3, true, 'male')).toBe('Os 2 melhores 1ºs colocados entre os grupos vão à final.');
  });
});

describe('kobCutChanceOf', () => {
  it('4 grupos e 6 vagas: o 1º passa, o 2º depende dos outros, o 3º está fora', () => {
    expect([1, 2, 3].map((place) => kobCutChanceOf([4, 4, 4, 4], 6, place))).toEqual(['in', 'open', 'out']);
  });

  it('grupos de tamanhos diferentes seguem a regra do servidor, faixa a faixa', () => {
    expect([4, 5, 8].map((place) => kobCutChanceOf([8, 4], 9, place))).toEqual(['in', 'in', 'out']);
  });
});
