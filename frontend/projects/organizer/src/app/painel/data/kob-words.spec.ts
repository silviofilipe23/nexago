import { kobSideText, kobSlotText, kobWords } from './kob-words';

describe('kob-words', () => {
  it('usa o feminino só na categoria feminina', () => {
    expect(kobWords('female').fullTitle).toBe('Rainha da Praia');
    expect(kobWords('female').partner).toBe('parceira');
    expect(kobWords('female').ordinal(2)).toBe('2ª');
    expect(kobWords('male').fullTitle).toBe('Rei da Praia');
    expect(kobWords(null).ordinal(1)).toBe('1º');
  });

  it('reescreve os rótulos de vaga do servidor', () => {
    expect(kobSlotText('1º classificado', 'female')).toBe('1ª classificada');
    expect(kobSlotText('2º da 2ª fase', 'female')).toBe('2ª da 2ª fase');
    expect(kobSlotText('1º do grupo', 'female')).toBe('1ª do grupo');
    expect(kobSlotText('parceiro', 'female')).toBe('parceira');
    expect(kobSlotText('1º classificado', 'male')).toBe('1º classificado');
  });

  it('não mexe em nome de atleta', () => {
    expect(kobSideText('Marina Alves / Nanda Reis', 'female')).toBe('Marina Alves / Nanda Reis');
    expect(kobSideText('1º classificado / 4º classificado', 'female')).toBe('1ª classificada / 4ª classificada');
  });
});
