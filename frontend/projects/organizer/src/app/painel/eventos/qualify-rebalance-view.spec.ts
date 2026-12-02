import { brl } from '../data/plan-contracts';
import type { TeamLevelScore } from '../data/team-level-score';
import type { OrganizerTournamentCategory } from '../data/tournament.model';
import {
  canonicalCategoryId,
  distributionRows,
  rebalanceLinkOf,
  swapCandidates,
  swapConfirm,
  type RebalanceInscription,
} from './qualify-rebalance-view';

function category(id: string, over: Partial<OrganizerTournamentCategory> = {}): OrganizerTournamentCategory {
  return { id, name: id === 'open' ? 'Open Masculino' : `${id}`, bracketStatus: null, entryFee: 0, ...over } as OrganizerTournamentCategory;
}

const link = { qualifyCategoryId: 'open-q', mainCategoryId: 'open', spots: 2, directSpots: 2, promotedCount: 0 };

function tournament(over: { qualify?: Partial<OrganizerTournamentCategory> } = {}) {
  return {
    qualifyLinks: [link],
    categories: [category('open', { entryFee: 100 }), category('open-q', { entryFee: 120, ...over.qualify }), category('inic')],
  };
}

function insc(id: string, categoryId: string, over: Partial<RebalanceInscription> = {}): RebalanceInscription {
  return { id, categoryId, teamName: id, viaQualify: false, paymentStatus: 'paid', paidAmount: 0, onWaitlist: false, ...over };
}

function score(points: number | null, rating: number | null = null): TeamLevelScore {
  return { points, rating, members: [] };
}

describe('rebalanceLinkOf — quando a tela oferece o remanejamento', () => {
  it('na principal e no qualify', () => {
    expect(rebalanceLinkOf(tournament(), 'open')).toEqual(link);
    expect(rebalanceLinkOf(tournament(), 'open-q')).toEqual(link);
  });

  it('categoria sem qualify ou chave publicada: nada', () => {
    expect(rebalanceLinkOf(tournament(), 'inic')).toBeNull();
    expect(rebalanceLinkOf(tournament({ qualify: { bracketStatus: 'published' } }), 'open')).toBeNull();
    expect(rebalanceLinkOf(null, 'open')).toBeNull();
  });
});

describe('canonicalCategoryId — inscrição legada pelo nome', () => {
  it('casa pelo id ou pelo nome', () => {
    expect(canonicalCategoryId(tournament(), 'open')).toBe('open');
    expect(canonicalCategoryId(tournament(), 'Open Masculino')).toBe('open');
    expect(canonicalCategoryId(tournament(), 'outra')).toBeNull();
  });
});

describe('swapCandidates — com quem a dupla pode trocar', () => {
  const all = [
    insc('m1', 'open'),
    insc('q-fraca', 'open-q'),
    insc('q-forte', 'open-q'),
    insc('q-espera', 'open-q', { paymentStatus: 'waitlist' }),
    insc('i1', 'inic'),
  ];
  const scores = new Map([
    ['q-fraca', score(4)],
    ['q-forte', score(12)],
  ]);

  it('só duplas do outro lado, fora da lista de espera, mais fortes primeiro', () => {
    expect(swapCandidates(all[0]!, all, tournament(), scores).map((c) => c.id)).toEqual(['q-forte', 'q-fraca']);
    expect(swapCandidates(all[0]!, all, tournament(), scores)[0]!.scoreLabel).toBe('12 pts');
  });

  it('dupla paga mas na lista de espera não entra', () => {
    const paidOnWaitlist = insc('q-paga-espera', 'open-q', { onWaitlist: true });
    expect(swapCandidates(all[0]!, [...all, paidOnWaitlist], tournament(), scores).map((c) => c.id)).not.toContain('q-paga-espera');
    expect(swapCandidates(paidOnWaitlist, all, tournament(), scores)).toEqual([]);
  });

  it('vaga conquistada no qualify não troca', () => {
    expect(swapCandidates(insc('p', 'open', { viaQualify: true }), all, tournament(), scores)).toEqual([]);
  });
});

describe('swapConfirm — texto da troca', () => {
  const base = {
    from: insc('Ana / Bia', 'open', { teamName: 'Ana / Bia' }),
    to: insc('Caio / Davi', 'open-q', { teamName: 'Caio / Davi' }),
    tournament: tournament(),
  };

  it('diz quem vai para onde', () => {
    const c = swapConfirm({ ...base, fromScore: score(10), toScore: score(12) });
    expect(c.title).toBe('Trocar de lado');
    expect(c.message).toContain('Ana / Bia vai para o qualify e Caio / Davi entra direto na chave principal de Open Masculino.');
    expect(c.warning).toBeNull();
  });

  it('avisa quando a dupla que vai para a principal tem pontuação menor', () => {
    const c = swapConfirm({ ...base, fromScore: score(12), toScore: score(6) });
    expect(c.warning).toBe(
      'Caio / Davi (6 pts) entra na principal e Ana / Bia (12 pts) vai para o qualify: a troca contraria a pontuação de nível.',
    );
  });

  it('mostra a diferença de taxa de quem já pagou', () => {
    const c = swapConfirm({
      ...base,
      from: { ...base.from, paidAmount: 100 },
      fromScore: score(10),
      toScore: score(12),
    });
    expect(c.message).toContain(`Ana / Bia: Já pago: ${brl(10000)}. Taxa do qualify: ${brl(12000)}.`);
  });
});

describe('distributionRows — prévia da distribuição', () => {
  it('separa quem sobe de quem desce, com pontuação e diferença de taxa', () => {
    const rows = distributionRows(
      [
        { registrationId: 'q1', toSide: 'main', points: 14, rating: null },
        { registrationId: 'm1', toSide: 'qualify', points: 2, rating: 1500 },
      ],
      new Map([
        ['q1', insc('q1', 'open-q', { teamName: 'Forte', paidAmount: 120 })],
        ['m1', insc('m1', 'open', { teamName: 'Fraca' })],
      ]),
      tournament(),
    );
    expect(rows.up).toEqual([{ id: 'q1', name: 'Forte', scoreLabel: '14 pts', feeLine: jasmine.stringContaining('Diferença') }]);
    expect(rows.down).toEqual([{ id: 'm1', name: 'Fraca', scoreLabel: '2 pts · 1500', feeLine: '' }]);
  });
});
