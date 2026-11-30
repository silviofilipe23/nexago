import { tournamentSummaryFromDoc } from './tournaments-repository';

/** Classificados por grupo: mesma ordem do servidor ao gerar a chave
 *  (`organizer-category-ops.ts`) e do app (`tournament_document_mapper.dart`) —
 *  `categoryOps[cat].bracketConfig.qualifiersPerGroup` → `categories[].qualifiersPerGroup` → 2. */
describe('torneio do atleta · classificados por grupo efetivos', () => {
  function qualifiersOf(data: Record<string, unknown>): number {
    return tournamentSummaryFromDoc('t1', { name: 'Copa Teste', ...data }).categories[0]!.qualifiersPerGroup;
  }

  const category = (qualifiersPerGroup?: number) => ({
    id: 'cat-1',
    categoryName: 'Dupla Masculina',
    ...(qualifiersPerGroup !== undefined ? { qualifiersPerGroup } : {}),
  });

  it('sem nada configurado: 2, o padrão do servidor', () => {
    expect(qualifiersOf({ categories: [category()] })).toBe(2);
  });

  it('sem chave gerada: vale o da categoria', () => {
    expect(qualifiersOf({ categories: [category(3)] })).toBe(3);
  });

  it('chave gerada: o bracketConfig vence o da categoria', () => {
    const data = {
      categories: [category(2)],
      categoryOps: { 'cat-1': { bracketStatus: 'published', bracketConfig: { qualifiersPerGroup: 1 } } },
    };
    expect(qualifiersOf(data)).toBe(1);
  });

  it('bracketConfig sem qualifiersPerGroup (KOTC) cai na categoria', () => {
    const data = {
      categories: [category(3)],
      categoryOps: { 'cat-1': { bracketConfig: { qualifiersPerRound: 2 } } },
    };
    expect(qualifiersOf(data)).toBe(3);
  });

  it('bracketConfig de outra categoria não vaza', () => {
    const data = {
      categories: [category(2)],
      categoryOps: { 'cat-2': { bracketConfig: { qualifiersPerGroup: 4 } } },
    };
    expect(qualifiersOf(data)).toBe(2);
  });
});
