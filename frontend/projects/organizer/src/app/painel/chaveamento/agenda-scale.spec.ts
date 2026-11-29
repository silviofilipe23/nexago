import { BASE_SLOT_PX, FULL_CARD_PX, blockHeightPx, minuteHeights, minuteToY, minuteTops, yToMinute } from './agenda-scale';

const START = 480; // 08:00
const BASE = BASE_SLOT_PX / 30;
const sum = (values: readonly number[]) => values.reduce((total, value) => total + value, 0);

describe('agenda-scale', () => {
  describe('minuteHeights', () => {
    it('sem partida curta todo minuto fica na escala base', () => {
      const heights = minuteHeights([{ startMin: 480, durMin: 30 }, { startMin: 540, durMin: 45 }], START, 120);
      expect(heights.every((h) => h === BASE)).toBeTrue();
      expect(minuteTops(heights)[120]).toBeCloseTo(4 * BASE_SLOT_PX, 6);
    });

    it('amplia SÓ os minutos em que a partida curta está em quadra', () => {
      const heights = minuteHeights([{ startMin: 545, durMin: 11 }], START, 180); // 09:05–09:16
      expect(heights.filter((h) => h > BASE).length).toBe(11);
      expect(heights[64]).toBe(BASE);
      expect(heights[65]).toBeGreaterThan(BASE);
      expect(heights[75]).toBeGreaterThan(BASE);
      expect(heights[76]).toBe(BASE);
    });

    it('o minuto fica com o maior pedido entre as partidas que passam por ele', () => {
      const heights = minuteHeights([{ startMin: 480, durMin: 20 }, { startMin: 485, durMin: 10 }], START, 30);
      expect(heights[0]).toBeCloseTo(91 / 20, 6);
      expect(heights[5]).toBeCloseTo(91 / 10, 6);
      expect(heights[15]).toBeCloseTo(91 / 20, 6);
      expect(heights[20]).toBe(BASE);
    });

    it('ignora duração inválida e não explode com partida de segundos', () => {
      const heights = minuteHeights([{ startMin: 480, durMin: 0.1 }, { startMin: 520, durMin: 0 }, { startMin: 520, durMin: Number.NaN }], START, 60);
      expect(heights[0]).toBe(FULL_CARD_PX + 3);
      expect(heights.slice(1).every((h) => h === BASE)).toBeTrue();
    });

    it('jornada longa cresce só o que as partidas curtas pedem', () => {
      const heights = minuteHeights([{ startMin: 632, durMin: 9 }], START, 840); // 14h de eixo
      expect(sum(heights)).toBeCloseTo((840 - 9) * BASE + 91, 6);
    });
  });

  describe('minuteToY / yToMinute', () => {
    // 08:00–08:10 na base, 08:10–08:20 ampliado (10 px/min), 08:20–08:30 na base.
    const tops = minuteTops([...Array(10).fill(BASE), ...Array(10).fill(10), ...Array(10).fill(BASE)]);

    it('anda na escala do minuto em que está', () => {
      expect(minuteToY(480, START, tops)).toBe(0);
      expect(minuteToY(490, START, tops)).toBeCloseTo(10 * BASE, 6);
      expect(minuteToY(495.5, START, tops)).toBeCloseTo(10 * BASE + 55, 6);
      expect(minuteToY(510, START, tops)).toBeCloseTo(20 * BASE + 100, 6);
    });

    it('fora do trecho desenhado segue na escala base', () => {
      expect(minuteToY(540, START, tops)).toBeCloseTo(20 * BASE + 100 + BASE_SLOT_PX, 6);
      expect(minuteToY(450, START, tops)).toBeCloseTo(-BASE_SLOT_PX, 6);
    });

    it('um é o inverso do outro', () => {
      for (const min of [450, 480, 487.25, 490, 493, 499.9, 500, 509, 510, 555]) {
        expect(yToMinute(minuteToY(min, START, tops), START, tops)).toBeCloseTo(min, 6);
      }
    });
  });

  describe('blockHeightPx', () => {
    it('é o trecho real do eixo, sem piso', () => {
      const tops = minuteTops(Array(60).fill(8));
      expect(blockHeightPx({ startMin: 480, durMin: 30 }, START, tops)).toBe(237);
      expect(blockHeightPx({ startMin: 495, durMin: 15 }, START, tops)).toBe(117);
      expect(blockHeightPx({ startMin: 500, durMin: 5 }, START, tops)).toBe(37);
    });

    it('toda partida curta alcança a altura do card inteiro, por menor que seja', () => {
      for (const durMin of [1, 2, 3, 7, 9, 11.47, 13, 17, 19, 24]) {
        const block = { startMin: 632.15, durMin }; // começo quebrado, como na partida real
        const tops = minuteTops(minuteHeights([block], START, 300));
        expect(blockHeightPx(block, START, tops)).withContext(`${durMin} min`).toBe(FULL_CARD_PX);
      }
    });

    it('card que pede mais altura (nome em várias linhas) ganha exatamente o que pede', () => {
      const tall = { startMin: 600, durMin: 12, minPx: 131 };
      const plain = { startMin: 700, durMin: 12 };
      const tops = minuteTops(minuteHeights([tall, plain], START, 300));
      expect(blockHeightPx(tall, START, tops)).toBe(131);
      expect(blockHeightPx(plain, START, tops)).toBe(FULL_CARD_PX);
    });

    it('partida de 30min com nome comprido também amplia o trecho dela', () => {
      const block = { startMin: 540, durMin: 30, minPx: 128 };
      const tops = minuteTops(minuteHeights([block], START, 120));
      expect(blockHeightPx(block, START, tops)).toBe(128);
    });

    it('partida que já cabe na escala base não muda de altura', () => {
      const block = { startMin: 540, durMin: 30 };
      const tops = minuteTops(minuteHeights([block], START, 120));
      expect(blockHeightPx(block, START, tops)).toBe(BASE_SLOT_PX - 3);
    });

    it('partidas no mesmo trecho mantêm a proporção das durações', () => {
      const tops = minuteTops(minuteHeights([{ startMin: 540, durMin: 20 }, { startMin: 545, durMin: 10 }], START, 120));
      const short = blockHeightPx({ startMin: 545, durMin: 10 }, START, tops) + 3;
      const inside = blockHeightPx({ startMin: 545, durMin: 5 }, START, tops) + 3;
      expect(short / inside).toBeCloseTo(2, 6);
    });

    it('o card curto termina antes do início do jogo seguinte da quadra', () => {
      const first = { startMin: 531.15, durMin: 11.47 };
      const next = { startMin: 544.9, durMin: 21 };
      const tops = minuteTops(minuteHeights([first, next], START, 120));
      const bottom = minuteToY(first.startMin, START, tops) + blockHeightPx(first, START, tops);
      expect(bottom).toBeLessThan(minuteToY(next.startMin, START, tops));
    });
  });
});
