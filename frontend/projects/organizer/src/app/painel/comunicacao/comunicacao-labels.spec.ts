import { charCountLabel, historyCountLabel, isNearMessageLimit, pushDeliveredLabel, sentAtLabel } from './comunicacao-labels';

describe('comunicacao-labels', () => {
  describe('charCountLabel', () => {
    it('usa o singular com 1 caractere', () => {
      expect(charCountLabel(1)).toBe('1 caractere');
    });

    it('usa o plural com 0 e com vários', () => {
      expect(charCountLabel(0)).toBe('0 caracteres');
      expect(charCountLabel(42)).toBe('42 caracteres');
    });

    it('mostra o teto quando a mensagem chega perto do limite', () => {
      expect(isNearMessageLimit(399)).toBeFalse();
      expect(isNearMessageLimit(400)).toBeTrue();
      expect(charCountLabel(450)).toBe('450 caracteres de 500');
    });
  });

  describe('historyCountLabel', () => {
    it('conta o que foi carregado quando não há mais páginas', () => {
      expect(historyCountLabel(0, false)).toBe('0 enviados');
      expect(historyCountLabel(1, false)).toBe('1 enviado');
      expect(historyCountLabel(7, false)).toBe('7 enviados');
    });

    it('marca "N+" quando ainda há páginas por carregar', () => {
      expect(historyCountLabel(20, true)).toBe('20+ enviados');
    });
  });

  describe('sentAtLabel', () => {
    const now = new Date(2026, 11, 15, 18, 30);

    it('mostra só a hora pra avisos de hoje', () => {
      expect(sentAtLabel(new Date(2026, 11, 15, 8, 5), now)).toBe('08:05');
    });

    it('mostra data e hora pra avisos de outros dias', () => {
      expect(sentAtLabel(new Date(2026, 11, 14, 21, 0), now)).toBe('14/12 · 21:00');
    });
  });

  it('pushDeliveredLabel concorda número', () => {
    expect(pushDeliveredLabel(1)).toBe('1 push entregue');
    expect(pushDeliveredLabel(12)).toBe('12 push entregues');
  });
});
