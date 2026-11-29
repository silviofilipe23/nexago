import { BASE_SLOT_PX, MAX_SLOT_PX, blockDensity, blockHeightPx, slotHeightPx } from './agenda-scale';

describe('agenda-scale', () => {
  describe('slotHeightPx', () => {
    it('sem partida desenhada fica na escala base', () => {
      expect(slotHeightPx([])).toBe(BASE_SLOT_PX);
    });

    it('jornada só com partidas de 30min ou mais não ganha zoom', () => {
      expect(slotHeightPx([30, 45, 60])).toBe(BASE_SLOT_PX);
    });

    it('amplia o eixo até a partida mais curta caber com horário e as duas equipes', () => {
      const slot = slotHeightPx([30, 19, 11]);
      expect(slot).toBeGreaterThan(BASE_SLOT_PX);
      expect(blockDensity(blockHeightPx(11, slot))).toBe('compact');
    });

    it('para no teto quando a partida é curta demais', () => {
      expect(slotHeightPx([2, 30])).toBe(MAX_SLOT_PX);
    });

    it('ignora duração zerada ou inválida', () => {
      expect(slotHeightPx([0, -3, Number.NaN, 30])).toBe(BASE_SLOT_PX);
    });
  });

  describe('blockHeightPx', () => {
    it('é proporcional à duração, sem piso', () => {
      const slot = 240;
      expect(blockHeightPx(30, slot)).toBe(237);
      expect(blockHeightPx(15, slot)).toBe(117);
      expect(blockHeightPx(5, slot)).toBe(37);
    });
  });

  describe('blockDensity', () => {
    it('escolhe o que cabe na altura', () => {
      expect(blockDensity(109)).toBe('full');
      expect(blockDensity(80)).toBe('compact');
      expect(blockDensity(50)).toBe('row');
      expect(blockDensity(30)).toBe('line');
    });
  });
});
