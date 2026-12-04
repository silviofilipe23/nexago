import { parsePrizeDraw, parsePrizeDrawEntry, toMillis } from './prize-draw.model';

describe('prize-draw.model', () => {
  it('converte Timestamp, {seconds} e número para milissegundos', () => {
    expect(toMillis({ toMillis: () => 1234 })).toBe(1234);
    expect(toMillis({ seconds: 2, nanoseconds: 5_000_000 })).toBe(2005);
    expect(toMillis(99)).toBe(99);
    expect(toMillis(null)).toBeNull();
    expect(toMillis('ontem')).toBeNull();
  });

  it('lê o doc com valores neutros quando faltam campos', () => {
    const draw = parsePrizeDraw('t1', {});
    expect(draw.tournamentId).toBe('t1');
    expect(draw.status).toBe('draft');
    expect(draw.rules).toEqual({ onePrizePerAthlete: true, requirePresence: true });
    expect(draw.prizes).toEqual([]);
    expect(draw.nextLuckyNumber).toBe(1);
  });

  it('lê brindes, awards e registro', () => {
    const draw = parsePrizeDraw('t1', {
      status: 'live',
      rules: { onePrizePerAthlete: false, requirePresence: true },
      drawAt: { toMillis: () => 500 },
      prizes: [
        {
          id: 'p1',
          name: 'Bola',
          quantity: 2,
          eligibility: 'all',
          status: 'published',
          requirements: [{ id: 'r1', type: 'follow', handle: '@apoio' }],
          awards: [{ index: 0, uid: 'u1', displayName: 'Ana', luckyNumber: 7, drawnAt: { seconds: 1 }, status: 'pending' }],
        },
      ],
      entrantCounts: { p1: 12 },
      log: [{ index: 0, kind: 'drawn', prizeId: 'p1', awardIndex: 0, uid: 'u1', eligibleCount: 12, hash: 'abc', at: 10 }],
    });
    expect(draw.rules.onePrizePerAthlete).toBeFalse();
    expect(draw.drawAt).toBe(500);
    expect(draw.prizes[0]!.requirements[0]!.handle).toBe('@apoio');
    expect(draw.prizes[0]!.awards[0]!.drawnAt).toBe(1000);
    expect(draw.entrantCounts['p1']).toBe(12);
    expect(draw.log[0]!.eligibleCount).toBe(12);
  });

  it('lê a entrada com declarações e código de retirada', () => {
    const entry = parsePrizeDrawEntry('u1', {
      luckyNumber: 31,
      instagramHandle: '@ana',
      prizeIds: ['p1'],
      declarations: { p1: { r1: { toMillis: () => 42 } } },
      wins: [{ prizeId: 'p1', awardIndex: 0, pickupCode: 'BR-7K2M' }],
    });
    expect(entry.uid).toBe('u1');
    expect(entry.declarations['p1']!['r1']).toBe(42);
    expect(entry.wins[0]!.pickupCode).toBe('BR-7K2M');
  });
});
