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
    expect(kobSideText('1º classificado / 4º classificado', 'female')).toBe('1ª e 4ª classificadas');
    expect(kobSideText('2º classificado / 3º classificado', 'male')).toBe('2º e 3º classificados');
  });

  it('na final, a segunda pessoa é a parceria de quem chegou, não outra colocação', () => {
    expect(kobSideText('1º da 2ª fase / parceiro', 'female')).toBe('1ª da 2ª fase e parceira');
    expect(kobSideText('2º do grupo / parceiro', 'male')).toBe('2º do grupo e parceiro');
  });
});
