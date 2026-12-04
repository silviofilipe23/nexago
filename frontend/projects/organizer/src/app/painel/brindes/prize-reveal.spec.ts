import { PRIZE_ROLL_MS, prizeRevealPhaseAt, prizeRollProgressAt, rollingLuckyNumberAt } from './prize-reveal';

describe('prize-reveal', () => {
  it('sem sorteio, telão parado', () => {
    expect(prizeRevealPhaseAt(null, 5000)).toBe('idle');
  });

  it('gira até PRIZE_ROLL_MS depois do drawnAt do servidor e então revela', () => {
    expect(prizeRevealPhaseAt(10_000, 10_000)).toBe('rolling');
    expect(prizeRevealPhaseAt(10_000, 10_000 + PRIZE_ROLL_MS - 1)).toBe('rolling');
    expect(prizeRevealPhaseAt(10_000, 10_000 + PRIZE_ROLL_MS)).toBe('revealed');
  });

  it('quem conecta depois cai direto na revelação; relógio atrasado ainda gira', () => {
    expect(prizeRevealPhaseAt(10_000, 99_000)).toBe('revealed');
    expect(prizeRevealPhaseAt(10_000, 8_000)).toBe('rolling');
  });

  it('progresso limitado entre 0 e 1', () => {
    expect(prizeRollProgressAt(10_000, 9_000)).toBe(0);
    expect(prizeRollProgressAt(10_000, 10_000 + PRIZE_ROLL_MS / 2)).toBeCloseTo(0.5);
    expect(prizeRollProgressAt(10_000, 50_000)).toBe(1);
  });

  it('número girando fica no intervalo, é determinístico e não entrega o ganhador', () => {
    for (let now = 0; now < 5000; now += 100) {
      const n = rollingLuckyNumberAt(now, 40, 7);
      expect(n).toBeGreaterThanOrEqual(1);
      expect(n).toBeLessThanOrEqual(40);
      expect(n).not.toBe(7);
      expect(rollingLuckyNumberAt(now, 40, 7)).toBe(n);
    }
    expect(rollingLuckyNumberAt(123, 1, 1)).toBe(1);
  });
});
