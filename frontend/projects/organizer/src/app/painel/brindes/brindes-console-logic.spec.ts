import type { Prize, PrizeAward, PrizeDraw } from '../data/prize-draw.model';
import {
  defaultPrizeId,
  drawBlockOf,
  drawOutcomeMessage,
  instagramProfileUrl,
  nextUnitLabel,
  pickupCodeOf,
  prizeQueue,
} from './brindes-console-logic';
import { prizeAppUrl, prizeReceiptUrl, prizeTelaoUrl } from './prize-draw-links';

function award(index: number, status: PrizeAward['status']): PrizeAward {
  return {
    index,
    uid: `u${index}`,
    displayName: 'A',
    photoUrl: null,
    luckyNumber: 1,
    drawnAt: 1,
    status,
    resolvedAt: null,
    unmetRequirementId: null,
    checkedRequirementIds: [],
  };
}

function prize(id: string, extra: Partial<Prize> = {}): Prize {
  return {
    id,
    name: id,
    quantity: 1,
    sponsorName: null,
    imageUrl: null,
    eligibility: 'all',
    requirements: [],
    status: 'published',
    awards: [],
    ...extra,
  };
}

function draw(prizes: Prize[], status: PrizeDraw['status'] = 'live'): PrizeDraw {
  return {
    tournamentId: 't',
    status,
    rules: { onePrizePerAthlete: true, requirePresence: true },
    drawAt: null,
    prizes,
    entrantCounts: {},
    nextLuckyNumber: 1,
    log: [],
    genesisHash: '',
    headHash: '',
  };
}

describe('brindes-console-logic', () => {
  it('fila só com publicados; padrão é o primeiro que ainda pede ação', () => {
    const d = draw([
      prize('feito', { awards: [award(0, 'delivered')] }),
      prize('rascunho', { status: 'draft' }),
      prize('aberto'),
    ]);
    expect(prizeQueue(d).map((p) => p.id)).toEqual(['feito', 'aberto']);
    expect(defaultPrizeId(d)).toBe('aberto');
  });

  it('brinde com ganhador pendente continua pedindo ação mesmo sem unidade', () => {
    expect(defaultPrizeId(draw([prize('p', { awards: [award(0, 'pending')] }), prize('q')]))).toBe('p');
  });

  it('só sorteia ao vivo e com unidade sobrando', () => {
    expect(drawBlockOf(draw([], 'open'), prize('p'))).toBe('not_live');
    expect(drawBlockOf(draw([]), prize('p', { awards: [award(0, 'pending')] }))).toBe('exhausted');
    expect(drawBlockOf(draw([]), prize('p', { awards: [award(0, 'absent')] }))).toBeNull();
  });

  it('rótulo da próxima unidade', () => {
    expect(nextUnitLabel(prize('p', { quantity: 3, awards: [award(0, 'pending'), award(1, 'absent')] }))).toBe('2 de 3');
  });

  it('mensagens claras para stale, exhausted e no_eligible', () => {
    expect(drawOutcomeMessage('drawn')).toBeNull();
    expect(drawOutcomeMessage('stale')).toContain('outro aparelho');
    expect(drawOutcomeMessage('exhausted')).toContain('Todas as unidades');
    expect(drawOutcomeMessage('no_eligible')).toContain('Ninguém elegível');
  });

  it('código de retirada da unidade certa', () => {
    const entry = {
      uid: 'u',
      displayName: 'A',
      photoUrl: null,
      luckyNumber: 1,
      instagramHandle: null,
      prizeIds: [],
      declarations: {},
      wins: [
        { prizeId: 'p', awardIndex: 0, pickupCode: 'BR-AAAA' },
        { prizeId: 'p', awardIndex: 2, pickupCode: 'BR-7K2M' },
      ],
    };
    expect(pickupCodeOf(entry, 'p', 2)).toBe('BR-7K2M');
    expect(pickupCodeOf(entry, 'q', 0)).toBeNull();
    expect(pickupCodeOf(null, 'p', 0)).toBeNull();
  });

  it('link do Instagram só de @ válido', () => {
    expect(instagramProfileUrl('@camila.duarte')).toBe('https://www.instagram.com/camila.duarte/');
    expect(instagramProfileUrl('javascript:alert(1)')).toBeNull();
    expect(instagramProfileUrl(null)).toBeNull();
  });

  it('links públicos e de divulgação', () => {
    expect(prizeTelaoUrl('https://org.nexago.com.br/', 't1')).toBe('https://org.nexago.com.br/brindes/t1');
    expect(prizeReceiptUrl('https://org.nexago.com.br', 't1')).toBe('https://org.nexago.com.br/brindes/t1/comprovante');
    expect(prizeAppUrl('https://atleta.nexago.com.br/', 't1')).toBe('https://atleta.nexago.com.br/torneios/t1/brindes');
  });
});
