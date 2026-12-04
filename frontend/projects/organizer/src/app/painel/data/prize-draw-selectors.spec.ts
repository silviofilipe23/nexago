import type { Prize, PrizeAward, PrizeDraw, PrizeLogEntry } from './prize-draw.model';
import {
  logRowOf,
  luckyLabel,
  prizeDrawTotals,
  prizeRowSummary,
  remainingUnits,
  requirementsShortLabel,
  telaoFocusOf,
  winnersOf,
} from './prize-draw-selectors';

function award(index: number, status: PrizeAward['status'], extra: Partial<PrizeAward> = {}): PrizeAward {
  return {
    index,
    uid: `u${index}`,
    displayName: `Atleta ${index}`,
    photoUrl: null,
    luckyNumber: index + 1,
    drawnAt: 1000 * (index + 1),
    status,
    resolvedAt: null,
    unmetRequirementId: null,
    checkedRequirementIds: [],
    ...extra,
  };
}

function prize(extra: Partial<Prize> = {}): Prize {
  return {
    id: 'p1',
    name: 'Kit viseira',
    quantity: 3,
    sponsorName: null,
    imageUrl: null,
    eligibility: 'all',
    requirements: [],
    status: 'published',
    awards: [],
    ...extra,
  };
}

function draw(extra: Partial<PrizeDraw> = {}): PrizeDraw {
  return {
    tournamentId: 't1',
    status: 'live',
    rules: { onePrizePerAthlete: true, requirePresence: true },
    drawAt: null,
    prizes: [],
    entrantCounts: {},
    nextLuckyNumber: 1,
    log: [],
    genesisHash: '',
    headHash: '',
    ...extra,
  };
}

function log(index: number, kind: PrizeLogEntry['kind'], awardIndex: number | null = null): PrizeLogEntry {
  return { index, at: index, hash: `h${index}`, kind, prizeId: 'p1', awardIndex, uid: null, eligibleCount: kind === 'drawn' ? 10 : null };
}

describe('prize-draw-selectors', () => {
  it('unidades restantes descontam só pending e delivered', () => {
    const p = prize({ awards: [award(0, 'delivered'), award(1, 'absent'), award(2, 'unmet'), award(3, 'pending')] });
    expect(remainingUnits(p)).toBe(1);
  });

  it('unidades restantes nunca ficam negativas', () => {
    expect(remainingUnits(prize({ quantity: 1, awards: [award(0, 'pending'), award(1, 'delivered')] }))).toBe(0);
  });

  it('resumo da linha: contagem na lista, situação e apoiador', () => {
    const p = prize({ sponsorName: 'Açaí', awards: [award(0, 'pending')] });
    const row = prizeRowSummary(p, { status: 'open', entrantCounts: { p1: 134 } });
    expect(row.entrants).toBe(134);
    expect(row.used).toBe(1);
    expect(row.remaining).toBe(2);
    expect(row.sponsorLabel).toBe('Oferecido por Açaí');
    expect(row.statusLabel).toBe('Lista aberta');
  });

  it('situação: rascunho, sorteado e entregue', () => {
    expect(prizeRowSummary(prize({ status: 'draft' }), draw()).statusLabel).toBe('Rascunho');
    const sorteado = prize({ quantity: 1, awards: [award(0, 'pending')] });
    expect(prizeRowSummary(sorteado, draw()).statusLabel).toBe('Sorteado');
    const entregue = prize({ quantity: 1, awards: [award(0, 'delivered')] });
    expect(prizeRowSummary(entregue, draw()).statusLabel).toBe('Entregue');
  });

  it('totais do sorteio', () => {
    const d = draw({
      prizes: [prize({ awards: [award(0, 'delivered'), award(1, 'pending')] }), prize({ id: 'p2', quantity: 10, status: 'draft' })],
    });
    expect(prizeDrawTotals(d)).toEqual({ prizes: 2, published: 1, units: 13, drawn: 2, delivered: 1 });
    expect(prizeDrawTotals(null).units).toBe(0);
  });

  it('rótulo curto dos requisitos sem repetir tipo', () => {
    expect(requirementsShortLabel([])).toBe('Nenhum');
    expect(
      requirementsShortLabel([
        { id: 'a', type: 'follow', handle: '@x', url: null, text: null },
        { id: 'b', type: 'follow', handle: '@y', url: null, text: null },
        { id: 'c', type: 'post_tag', handle: '@x', url: null, text: null },
      ]),
    ).toBe('Seguir · Postar e marcar');
  });

  it('número da sorte com três dígitos', () => {
    expect(luckyLabel(31)).toBe('031');
    expect(luckyLabel(1234)).toBe('1234');
  });

  it('telão: espera o primeiro brinde com unidade sobrando', () => {
    const cheio = prize({ id: 'p0', quantity: 1, awards: [award(0, 'delivered')] });
    const d = draw({ prizes: [cheio, prize()] });
    const focus = telaoFocusOf(d);
    expect(focus.kind).toBe('waiting');
    expect(focus.prize?.id).toBe('p1');
  });

  it('telão: mostra o último sorteado pelo registro, mesmo se depois ficou ausente', () => {
    const p = prize({ awards: [award(0, 'absent'), award(1, 'pending')] });
    const d = draw({ prizes: [p], log: [log(0, 'drawn', 0), log(1, 'absent', 0), log(2, 'drawn', 1)] });
    expect(telaoFocusOf(d).award?.index).toBe(1);
    const d2 = draw({ prizes: [p], log: [log(0, 'drawn', 0), log(1, 'absent', 0)] });
    expect(telaoFocusOf(d2).award?.status).toBe('absent');
  });

  it('telão: encerrado lista só quem ficou com unidade, na ordem do sorteio', () => {
    const p = prize({ awards: [award(1, 'delivered'), award(0, 'absent'), award(2, 'pending', { drawnAt: 1 })] });
    const d = draw({ status: 'closed', prizes: [p] });
    expect(telaoFocusOf(d).kind).toBe('closed');
    expect(winnersOf(d).map((w) => w.award.index)).toEqual([2, 1]);
  });

  it('registro: texto de não cumpriu traz o requisito', () => {
    const p = prize({
      requirements: [{ id: 'r1', type: 'post_tag', handle: '@apoio', url: null, text: null }],
      awards: [award(0, 'unmet', { unmetRequirementId: 'r1', displayName: 'Diego', luckyNumber: 77 })],
    });
    const row = logRowOf(log(3, 'unmet', 0), draw({ prizes: [p] }));
    expect(row.prizeName).toBe('Kit viseira');
    expect(row.text).toContain('Diego (077) não cumpriu requisito (Postar marcando @apoio)');
  });

  it('registro: sorteio informa os elegíveis', () => {
    const p = prize({ awards: [award(0, 'pending', { displayName: 'Camila', luckyNumber: 31 })] });
    expect(logRowOf(log(0, 'drawn', 0), draw({ prizes: [p] })).text).toBe('sorteado Camila (031) entre 10 elegíveis');
  });
});
