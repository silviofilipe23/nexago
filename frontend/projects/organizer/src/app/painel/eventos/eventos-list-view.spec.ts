import { eventCountLabel, inscritosLabel, matchesEventName, normalizeSearch } from './eventos-list-view';

describe('eventos-list-view', () => {
  describe('matchesEventName', () => {
    it('casa trecho do nome sem diferenciar maiúscula nem acento', () => {
      expect(matchesEventName('Goiânia Open', 'goiania')).toBeTrue();
      expect(matchesEventName('ABRAVA ULTRA', 'ultra')).toBeTrue();
      expect(matchesEventName('Queen & King of the court', 'KING')).toBeTrue();
    });

    it('termo vazio ou só espaços casa com tudo', () => {
      expect(matchesEventName('Qualquer', '')).toBeTrue();
      expect(matchesEventName('Qualquer', '   ')).toBeTrue();
    });

    it('não casa nome que não contém o termo', () => {
      expect(matchesEventName('Goiânia Open', 'copa')).toBeFalse();
    });
  });

  it('normalizeSearch tira acento e espaço das pontas', () => {
    expect(normalizeSearch('  Inscrições ')).toBe('inscricoes');
  });

  it('eventCountLabel usa o singular só com 1', () => {
    expect(eventCountLabel(0)).toBe('0 eventos');
    expect(eventCountLabel(1)).toBe('1 evento');
    expect(eventCountLabel(7)).toBe('7 eventos');
  });

  describe('inscritosLabel', () => {
    it('soma as contagens conhecidas', () => {
      expect(inscritosLabel([16, 65, 5])).toBe('86 inscritos');
    });

    it('marca o total como piso quando falta a contagem de algum torneio', () => {
      expect(inscritosLabel([16, null])).toBe('16+ inscritos');
    });

    it('usa o singular só com exatamente 1', () => {
      expect(inscritosLabel([1])).toBe('1 inscrito');
      expect(inscritosLabel([])).toBe('0 inscritos');
    });
  });
});
