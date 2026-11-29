import { BASE_SLOT_PX, FULL_CARD_PX, agendaScale, blockHeightPx, minuteToY, yToMinute, type AgendaSpan } from './agenda-scale';

const START = 480; // 08:00
const BASE = BASE_SLOT_PX / 30;
const total = (blocks: readonly AgendaSpan[], minutes: number) => minuteToY(START + minutes, agendaScale(blocks, START, minutes));

describe('agenda-scale', () => {
  describe('agendaScale', () => {
    it('sem partida curta o eixo inteiro fica na escala base', () => {
      const scale = agendaScale([{ startMin: 480, durMin: 30 }, { startMin: 540, durMin: 45 }], START, 120);
      expect(scale.mins).toEqual([480, 600]);
      expect(scale.ys[1]).toBeCloseTo(4 * BASE_SLOT_PX, 6);
    });

    it('amplia SÓ o trecho exato em que a partida curta está em quadra', () => {
      const scale = agendaScale([{ startMin: 545.4, durMin: 11.2 }], START, 180); // 09:05:24–09:16:36
      expect(scale.mins).toEqual([480, 545.4, 556.6, 660]);
      expect(minuteToY(545.4, scale)).toBeCloseTo(65.4 * BASE, 6);
      expect(minuteToY(556.6, scale) - minuteToY(545.4, scale)).toBeCloseTo(91, 6);
      expect(minuteToY(660, scale) - minuteToY(556.6, scale)).toBeCloseTo(103.4 * BASE, 6);
    });

    it('o trecho fica com o maior pedido entre as partidas que passam por ele', () => {
      const scale = agendaScale([{ startMin: 480, durMin: 20 }, { startMin: 485, durMin: 10 }], START, 30);
      expect(minuteToY(485, scale)).toBeCloseTo(5 * (91 / 20), 6);
      expect(minuteToY(495, scale) - minuteToY(485, scale)).toBeCloseTo(91, 6);
      expect(minuteToY(500, scale) - minuteToY(495, scale)).toBeCloseTo(5 * (91 / 20), 6);
      expect(minuteToY(510, scale) - minuteToY(500, scale)).toBeCloseTo(10 * BASE, 6);
    });

    it('ignora duração inválida', () => {
      const scale = agendaScale([{ startMin: 520, durMin: 0 }, { startMin: 520, durMin: Number.NaN }, { startMin: Number.NaN, durMin: 5 }], START, 60);
      expect(scale.mins).toEqual([480, 540]);
    });

    it('jornada longa cresce só o que as partidas curtas pedem', () => {
      expect(total([{ startMin: 632, durMin: 9 }], 840)).toBeCloseTo((840 - 9) * BASE + 91, 6);
    });

    it('partida de segundos custa só a altura do card dela, não minutos inteiros do eixo', () => {
      expect(total([{ startMin: 632.4, durMin: 1 / 3 }], 840)).toBeCloseTo((840 - 1 / 3) * BASE + 91, 6);
    });
  });

  describe('minuteToY / yToMinute', () => {
    // 08:00–08:10 na base, 08:10–08:20 ampliado (10 px/min), 08:20–08:30 na base.
    const scale = agendaScale([{ startMin: 490, durMin: 10, minPx: 97 }], START, 30);

    it('anda na escala do trecho em que está', () => {
      expect(minuteToY(480, scale)).toBe(0);
      expect(minuteToY(490, scale)).toBeCloseTo(10 * BASE, 6);
      expect(minuteToY(495.5, scale)).toBeCloseTo(10 * BASE + 55, 6);
      expect(minuteToY(510, scale)).toBeCloseTo(20 * BASE + 100, 6);
    });

    it('fora do trecho desenhado segue na escala base', () => {
      expect(minuteToY(540, scale)).toBeCloseTo(20 * BASE + 100 + BASE_SLOT_PX, 6);
      expect(minuteToY(450, scale)).toBeCloseTo(-BASE_SLOT_PX, 6);
    });

    it('um é o inverso do outro', () => {
      for (const min of [450, 480, 487.25, 490, 493, 499.9, 500, 509, 510, 555]) {
        expect(yToMinute(minuteToY(min, scale), scale)).toBeCloseTo(min, 6);
      }
    });
  });

  describe('blockHeightPx', () => {
    it('é o trecho real do eixo, sem piso', () => {
      const scale = agendaScale([{ startMin: 480, durMin: 60, minPx: 477 }], START, 60); // 8 px/min
      expect(blockHeightPx({ startMin: 480, durMin: 30 }, scale)).toBe(237);
      expect(blockHeightPx({ startMin: 495, durMin: 15 }, scale)).toBe(117);
      expect(blockHeightPx({ startMin: 500, durMin: 5 }, scale)).toBe(37);
    });

    it('toda partida curta alcança a altura do card inteiro, por menor que seja', () => {
      for (const durMin of [1 / 60, 0.2, 1 / 3, 1, 2, 3, 7, 9, 11.47, 13, 17, 19, 24]) {
        const block = { startMin: 632.15, durMin }; // começo quebrado, como na partida real
        expect(blockHeightPx(block, agendaScale([block], START, 300))).withContext(`${durMin} min`).toBe(FULL_CARD_PX);
      }
    });

    it('card que pede mais altura (nome em várias linhas) ganha exatamente o que pede', () => {
      const tall = { startMin: 600, durMin: 12, minPx: 131 };
      const plain = { startMin: 700, durMin: 12 };
      const scale = agendaScale([tall, plain], START, 300);
      expect(blockHeightPx(tall, scale)).toBe(131);
      expect(blockHeightPx(plain, scale)).toBe(FULL_CARD_PX);
    });

    it('partida de 30min com nome comprido também amplia o trecho dela', () => {
      const block = { startMin: 540, durMin: 30, minPx: 128 };
      expect(blockHeightPx(block, agendaScale([block], START, 120))).toBe(128);
    });

    it('partida que já cabe na escala base não muda de altura', () => {
      const block = { startMin: 540, durMin: 30 };
      expect(blockHeightPx(block, agendaScale([block], START, 120))).toBe(BASE_SLOT_PX - 3);
    });

    it('partidas no mesmo trecho mantêm a proporção das durações', () => {
      const scale = agendaScale([{ startMin: 540, durMin: 20 }, { startMin: 545, durMin: 10 }], START, 120);
      const short = blockHeightPx({ startMin: 545, durMin: 10 }, scale) + 3;
      const inside = blockHeightPx({ startMin: 545, durMin: 5 }, scale) + 3;
      expect(short / inside).toBeCloseTo(2, 6);
    });

    it('jornada sorteada: nenhum card fica abaixo do que pede nem cobre o jogo seguinte da quadra', () => {
      let seed = 20261129;
      const random = () => (seed = (seed * 1664525 + 1013904223) % 4294967296) / 4294967296;
      const courts: Required<AgendaSpan>[][] = [];
      for (let court = 0; court < 6; court++) {
        const list: Required<AgendaSpan>[] = [];
        let cursor = START + random() * 20;
        while (cursor < START + 800) {
          const durMin = random() < 0.3 ? 1 / 3 + random() * 6 : 6 + random() * 34; // 20s a 40min
          list.push({ startMin: cursor, durMin, minPx: 88 + Math.floor(random() * 3) * 22 }); // nome em 1 a 3 linhas
          cursor += durMin + random() * 12;
        }
        courts.push(list);
      }
      const scale = agendaScale(courts.flat(), START, 840);
      for (const list of courts) {
        list.forEach((block, i) => {
          const context = `${block.startMin.toFixed(2)} +${block.durMin.toFixed(2)}`;
          const height = blockHeightPx(block, scale);
          expect(height).withContext(context).toBeGreaterThanOrEqual(block.minPx);
          const next = list[i + 1];
          if (next) expect(minuteToY(block.startMin, scale) + height).withContext(context).toBeLessThanOrEqual(minuteToY(next.startMin, scale));
        });
      }
    });
  });
});
