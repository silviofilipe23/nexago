import { effectiveExtraQualifiers, effectiveOverallQualifiers, effectiveQualifiersPerGroup, tournamentFromDoc } from './tournaments-repository';

/** Classificados por grupo: mesma ordem do servidor ao gerar a chave
 *  (`organizer-category-ops.ts`) e do app (`tournament_document_mapper.dart`) —
 *  `categoryOps[cat].bracketConfig.qualifiersPerGroup` → `categories[].qualifiersPerGroup` → 2. */
describe('torneio · classificados por grupo efetivos', () => {
  function qualifiersOf(data: Record<string, unknown>): number {
    const category = tournamentFromDoc('t1', data, null).categories[0]!;
    return effectiveQualifiersPerGroup(category);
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

  it('o valor declarado da categoria fica intacto (Gerar chave e wizard leem ele)', () => {
    const data = {
      categories: [category(2)],
      categoryOps: { 'cat-1': { bracketConfig: { qualifiersPerGroup: 1 } } },
    };
    expect(tournamentFromDoc('t1', data, null).categories[0]!.qualifiersPerGroup).toBe(2);
  });
});

/** Modo "melhores campanhas": `categoryOps[cat].bracketConfig.overallQualifiers` quando há
 *  `bracketConfig` (chave ausente lá = 0 = por grupo) → `categories[].overallQualifiers` → 0. */
describe('torneio · melhores campanhas efetivas', () => {
  function overallOf(data: Record<string, unknown>): number {
    return effectiveOverallQualifiers(tournamentFromDoc('t1', data, null).categories[0]!);
  }

  const category = (overallQualifiers?: unknown) => ({
    id: 'cat-1',
    categoryName: 'Dupla Masculina',
    qualifiersPerGroup: 2,
    ...(overallQualifiers !== undefined ? { overallQualifiers } : {}),
  });

  it('sem nada configurado: 0, o modo por grupo', () => {
    expect(overallOf({ categories: [category()] })).toBe(0);
  });

  it('sem chave gerada: vale o da categoria', () => {
    expect(overallOf({ categories: [category(16)] })).toBe(16);
  });

  it('chave gerada: o bracketConfig vence o da categoria', () => {
    const data = {
      categories: [category(16)],
      categoryOps: { 'cat-1': { bracketConfig: { qualifiersPerGroup: 3, overallQualifiers: 8 } } },
    };
    expect(overallOf(data)).toBe(8);
  });

  it('chave gerada por grupo (bracketConfig sem a chave) vence a categoria: 0', () => {
    const data = {
      categories: [category(16)],
      categoryOps: { 'cat-1': { bracketConfig: { qualifiersPerGroup: 2 } } },
    };
    expect(overallOf(data)).toBe(0);
  });

  it('categoryOps sem bracketConfig (chave ainda não gerada) cai na categoria', () => {
    const data = {
      categories: [category(8)],
      categoryOps: { 'cat-1': { bracketStatus: 'draft' } },
    };
    expect(overallOf(data)).toBe(8);
  });

  it('bracketConfig de outra categoria não vaza', () => {
    const data = {
      categories: [category()],
      categoryOps: { 'cat-2': { bracketConfig: { overallQualifiers: 16 } } },
    };
    expect(overallOf(data)).toBe(0);
  });

  it('valor inválido no doc vira 0', () => {
    expect(overallOf({ categories: [category(-4)] })).toBe(0);
    expect(overallOf({ categories: [category('dezesseis')] })).toBe(0);
  });

  it('o valor declarado da categoria fica intacto (Gerar chave e wizard leem ele)', () => {
    const data = {
      categories: [category(16)],
      categoryOps: { 'cat-1': { bracketConfig: { qualifiersPerGroup: 2 } } },
    };
    expect(tournamentFromDoc('t1', data, null).categories[0]!.overallQualifiers).toBe(16);
  });

  it('o número por grupo que o servidor grava de compatibilidade segue legível, sem mudar o modo', () => {
    const data = {
      categories: [category(16)],
      categoryOps: { 'cat-1': { bracketConfig: { qualifiersPerGroup: 3, overallQualifiers: 16 } } },
    };
    const cat = tournamentFromDoc('t1', data, null).categories[0]!;
    expect(effectiveOverallQualifiers(cat)).toBe(16);
    expect(effectiveQualifiersPerGroup(cat)).toBe(3);
  });
});

/** Modo "N por grupo + os melhores X-ésimos": `categoryOps[cat].bracketConfig.extraQualifiers`
 *  quando há `bracketConfig` (ausente lá = 0) → `categories[].extraQualifiers` → 0. "Melhores
 *  campanhas" vence, como no servidor. */
describe('torneio · vagas extras efetivas', () => {
  function extraOf(data: Record<string, unknown>): number {
    return effectiveExtraQualifiers(tournamentFromDoc('t1', data, null).categories[0]!);
  }

  const category = (fields: Record<string, unknown> = {}) => ({
    id: 'cat-1',
    categoryName: 'Dupla Masculina',
    qualifiersPerGroup: 3,
    ...fields,
  });

  it('sem nada configurado: 0, desligado', () => {
    expect(extraOf({ categories: [category()] })).toBe(0);
  });

  it('sem chave gerada: vale o da categoria', () => {
    expect(extraOf({ categories: [category({ extraQualifiers: 4 })] })).toBe(4);
  });

  it('só inteiro positivo liga o modo', () => {
    for (const raw of ['4', -1, 1.5, null, true]) {
      expect(extraOf({ categories: [category({ extraQualifiers: raw })] })).toBe(0);
    }
  });

  it('chave gerada: o bracketConfig decide, e o campo ausente lá é 0', () => {
    const published = (bracketConfig: Record<string, unknown>) => ({
      categories: [category({ extraQualifiers: 4 })],
      categoryOps: { 'cat-1': { bracketStatus: 'published', bracketConfig } },
    });
    expect(extraOf(published({ qualifiersPerGroup: 3, extraQualifiers: 2 }))).toBe(2);
    expect(extraOf(published({ qualifiersPerGroup: 2 }))).toBe(0);
  });

  it('melhores campanhas vence as vagas extras', () => {
    expect(extraOf({ categories: [category({ overallQualifiers: 16, extraQualifiers: 4 })] })).toBe(0);
  });
});
