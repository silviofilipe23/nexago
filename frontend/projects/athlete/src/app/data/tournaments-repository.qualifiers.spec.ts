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

/** Modo "melhores campanhas": `categoryOps[cat].bracketConfig.overallQualifiers` quando há
 *  `bracketConfig` (chave ausente ali = por grupo) → `categories[].overallQualifiers` → 0. */
describe('torneio do atleta · melhores campanhas efetivas', () => {
  function overallOf(data: Record<string, unknown>): number | undefined {
    return tournamentSummaryFromDoc('t1', { name: 'Copa Teste', ...data }).categories[0]!.overallQualifiers;
  }

  const category = (overallQualifiers?: number) => ({
    id: 'cat-1',
    categoryName: 'Dupla Masculina',
    ...(overallQualifiers !== undefined ? { overallQualifiers } : {}),
  });

  it('sem nada configurado: 0, classificação por grupo', () => {
    expect(overallOf({ categories: [category()] })).toBe(0);
  });

  it('sem chave gerada: vale o da categoria', () => {
    expect(overallOf({ categories: [category(16)] })).toBe(16);
  });

  it('chave gerada: o bracketConfig vence o da categoria', () => {
    const data = {
      categories: [category(16)],
      categoryOps: { 'cat-1': { bracketConfig: { overallQualifiers: 8, qualifiersPerGroup: 2 } } },
    };
    expect(overallOf(data)).toBe(8);
  });

  it('chave gerada sem overallQualifiers: por grupo, mesmo com a categoria em melhores campanhas', () => {
    const data = {
      categories: [category(16)],
      categoryOps: { 'cat-1': { bracketConfig: { qualifiersPerGroup: 2 } } },
    };
    expect(overallOf(data)).toBe(0);
  });

  it('bracketConfig de outra categoria não vaza', () => {
    const data = {
      categories: [category()],
      categoryOps: { 'cat-2': { bracketConfig: { overallQualifiers: 8 } } },
    };
    expect(overallOf(data)).toBe(0);
  });
});

/** Vagas extras ("2 por grupo + os 4 melhores 3ºs"): mesma regra do servidor
 *  (`resolveExtraQualifiers`) — com `bracketConfig` vale só ele (o servidor apaga o campo quando
 *  desligado); sem chave, a categoria. Inteiro > 0, senão 0; melhores campanhas vence. */
describe('torneio do atleta · vagas extras efetivas', () => {
  function extraOf(data: Record<string, unknown>): number | undefined {
    return tournamentSummaryFromDoc('t1', { name: 'Copa Teste', ...data }).categories[0]!.extraQualifiers;
  }

  const category = (fields: Record<string, unknown> = {}) => ({ id: 'cat-1', categoryName: 'Dupla Mista', ...fields });

  it('sem nada configurado: 0', () => {
    expect(extraOf({ categories: [category()] })).toBe(0);
  });

  it('sem chave gerada: vale o da categoria', () => {
    expect(extraOf({ categories: [category({ qualifiersPerGroup: 3, extraQualifiers: 4 })] })).toBe(4);
  });

  it('chave gerada: o bracketConfig vence o da categoria', () => {
    const data = {
      categories: [category({ qualifiersPerGroup: 3, extraQualifiers: 4 })],
      categoryOps: { 'cat-1': { bracketConfig: { qualifiersPerGroup: 3, extraQualifiers: 2 } } },
    };
    expect(extraOf(data)).toBe(2);
  });

  it('chave gerada sem extraQualifiers: sem vagas extras, mesmo com a categoria configurada', () => {
    const data = {
      categories: [category({ extraQualifiers: 4 })],
      categoryOps: { 'cat-1': { bracketConfig: { qualifiersPerGroup: 2 } } },
    };
    expect(extraOf(data)).toBe(0);
  });

  it('valor inválido (negativo ou fracionado) vira 0', () => {
    expect(extraOf({ categories: [category({ extraQualifiers: -2 })] })).toBe(0);
    expect(extraOf({ categories: [category({ extraQualifiers: 1.5 })] })).toBe(0);
  });

  it('melhores campanhas vence: com overallQualifiers > 0 não há vaga extra', () => {
    const data = {
      categories: [category()],
      categoryOps: { 'cat-1': { bracketConfig: { overallQualifiers: 8, extraQualifiers: 4 } } },
    };
    expect(extraOf(data)).toBe(0);
  });
});
