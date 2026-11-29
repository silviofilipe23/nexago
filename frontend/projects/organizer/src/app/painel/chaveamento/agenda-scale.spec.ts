import { BASE_SLOT_PX, MAX_SLOT_PX, blockDensity, blockHeightPx, minuteToY, slotHeights, slotTops, yToMinute } from './agenda-scale';

const START = 480; // 08:00

describe('agenda-scale', () => {
  describe('slotHeights', () => {
    it('sem partida curta todo slot fica na altura base', () => {
      expect(slotHeights([{ startMin: 480, durMin: 30 }, { startMin: 540, durMin: 45 }], START, 4)).toEqual([112, 112, 112, 112]);
    });

    it('amplia SÓ o slot onde a partida curta está', () => {
      const heights = slotHeights([{ startMin: 545, durMin: 11 }], START, 6);
      expect(heights[2]).toBeGreaterThan(BASE_SLOT_PX);
      expect(heights.filter((h) => h === BASE_SLOT_PX).length).toBe(5);
    });

    it('partida curta que atravessa dois slots amplia os dois e cabe legível', () => {
      const block = { startMin: 531, durMin: 11 }; // 08:51–09:02
      const heights = slotHeights([block], START, 4);
      expect(heights[1]).toBe(heights[2]!);
      expect(heights[0]).toBe(BASE_SLOT_PX);
      expect(blockDensity(blockHeightPx(block, START, slotTops(heights)))).toBe('compact');
    });

    it('o slot fica com o maior pedido entre as partidas que passam por ele', () => {
      const heights = slotHeights([{ startMin: 480, durMin: 20 }, { startMin: 485, durMin: 10 }], START, 1);
      expect(heights).toEqual([225]);
    });

    it('para no teto e ignora duração inválida', () => {
      expect(slotHeights([{ startMin: 480, durMin: 2 }, { startMin: 520, durMin: 0 }, { startMin: 520, durMin: Number.NaN }], START, 2)).toEqual([MAX_SLOT_PX, 112]);
    });

    it('jornada longa cresce só o que as partidas curtas pedem', () => {
      const heights = slotHeights([{ startMin: 632, durMin: 9 }], START, 28); // 14h de eixo
      expect(slotTops(heights)[28]).toBe(27 * 112 + 250);
    });
  });

  describe('minuteToY / yToMinute', () => {
    const tops = slotTops([112, 240, 112]);

    it('anda na escala do slot em que o minuto está', () => {
      expect(minuteToY(480, START, tops)).toBe(0);
      expect(minuteToY(495, START, tops)).toBe(56);
      expect(minuteToY(510, START, tops)).toBe(112);
      expect(minuteToY(525, START, tops)).toBe(232);
      expect(minuteToY(570, START, tops)).toBe(464);
    });

    it('fora dos slots desenhados segue na escala base', () => {
      expect(minuteToY(600, START, tops)).toBe(464 + 112);
      expect(minuteToY(450, START, tops)).toBe(-112);
    });

    it('um é o inverso do outro', () => {
      for (const min of [450, 480, 497, 510, 533, 569, 570, 615]) {
        expect(yToMinute(minuteToY(min, START, tops), START, tops)).toBeCloseTo(min, 6);
      }
    });
  });

  describe('blockHeightPx', () => {
    it('é o trecho real do eixo, sem piso', () => {
      const tops = slotTops([240, 240]);
      expect(blockHeightPx({ startMin: 480, durMin: 30 }, START, tops)).toBe(237);
      expect(blockHeightPx({ startMin: 495, durMin: 15 }, START, tops)).toBe(117);
      expect(blockHeightPx({ startMin: 500, durMin: 5 }, START, tops)).toBe(37);
    });

    it('a partida que definiu a escala do slot cai exatamente em compact, sem erro de arredondamento', () => {
      for (const durMin of [8, 9, 11, 13, 17, 19]) {
        const block = { startMin: 632, durMin };
        const tops = slotTops(slotHeights([block], START, 10));
        expect(blockDensity(blockHeightPx(block, START, tops))).withContext(`${durMin} min`).toBe('compact');
      }
    });

    it('partidas no mesmo trecho mantêm a proporção das durações', () => {
      const tops = slotTops(slotHeights([{ startMin: 540, durMin: 10 }], START, 4));
      const short = blockHeightPx({ startMin: 540, durMin: 10 }, START, tops) + 3;
      const long = blockHeightPx({ startMin: 545, durMin: 20 }, START, tops) + 3;
      expect(long / short).toBeCloseTo(2, 6);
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
