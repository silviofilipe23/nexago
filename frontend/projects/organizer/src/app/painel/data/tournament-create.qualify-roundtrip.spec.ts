import { deleteField, type FieldValue } from 'firebase/firestore';
import {
  emptyCategoryDraft,
  emptyTournamentDraft,
  publishBlockReasonForUnsupportedBrackets,
  qualifyDraftError,
  qualifyRemovalError,
  type CategoryQualifyDraft,
  type TournamentCategoryDraft,
  type TournamentCreateDraft,
} from './tournament-create.model';
import { tournamentDraftFromFirestore, tournamentDraftToFirestore } from './tournament-create-mapper';

/**
 * Qualify pelo wizard. A gravação reescreve o array `categories` inteiro: um erro de mapeamento
 * aqui apaga a categoria de qualify (ou o vínculo) de um torneio real sem dar erro nenhum.
 */

const START = new Date('2026-12-12T12:00:00Z');
const START_TS = { toDate: () => START };

const QUALIFY: CategoryQualifyDraft = {
  categoryId: 'q-1',
  spots: 4,
  capacity: 16,
  priceCents: 6000,
  startsAt: null,
  promotedCount: 0,
  locked: false,
};

function mainCategory(overrides: Partial<TournamentCategoryDraft> = {}): TournamentCategoryDraft {
  return {
    ...emptyCategoryDraft('main-1'),
    name: 'Masculino Open',
    spots: 12,
    bracketSystem: 'singleElimination',
    qualify: { ...QUALIFY },
    ...overrides,
  };
}

function draftWith(categories: TournamentCategoryDraft[], overrides: Partial<TournamentCreateDraft> = {}): TournamentCreateDraft {
  return { ...emptyTournamentDraft(), name: 'Open', startAt: START, endAt: START, categories, ...overrides };
}

function save(draft: TournamentCreateDraft, isUpdate = false): Record<string, unknown> {
  return tournamentDraftToFirestore({ draft, managerId: 'mgr-1', publish: true, isUpdate, existingListingStatus: 'open' });
}

function categoriesOf(data: Record<string, unknown>): Array<Record<string, unknown>> {
  return data['categories'] as Array<Record<string, unknown>>;
}

/** O que o Firestore devolve na leitura: `Timestamp` vira objeto com `toDate`. */
function asStored(data: Record<string, unknown>): Record<string, unknown> {
  return { ...data, startAt: START_TS, endAt: START_TS };
}

describe('qualify · gravação pelo wizard', () => {
  it('grava a principal e a de qualify, e o vínculo sem os campos do servidor', () => {
    const data = save(draftWith([mainCategory()]));
    const categories = categoriesOf(data);
    expect(categories.length).toBe(2);

    const [main, qualify] = categories;
    expect(main!['id']).toBe('main-1');
    expect(main!['maxTeams']).toBe(12);
    expect(qualify!['id']).toBe('q-1');
    expect(qualify!['bracketFormat']).toBe('qualify_knockout');
    expect(qualify!['maxTeams']).toBe(16);
    expect(qualify!['spotsTotal']).toBe(16);
    expect(qualify!['spotsLeft']).toBe(16);
    expect(qualify!['entryFeeCents']).toBe(6000);
    expect(qualify!['useDefaultPrice']).toBe(false);
    expect(qualify!['categoryName']).toBe('Masculino Open · Qualify');
    expect(qualify!['prizes']).toEqual([]);

    const link = (data['qualify'] as Record<string, Record<string, unknown>>)['q-1'];
    expect(link).toEqual({ mainCategoryId: 'main-1', spots: 4, directSpots: 12 });
    expect('promotedCount' in link!).toBeFalse();
  });

  it('`totalSpots` conta o limite do qualify na capacidade do torneio', () => {
    expect(save(draftWith([mainCategory()]))['capacity']).toBe(28);
  });

  it('principal com promovidas grava `maxTeams` = vagas diretas + promovidas', () => {
    const data = save(draftWith([mainCategory({ qualify: { ...QUALIFY, promotedCount: 4 } })]), true);
    expect(categoriesOf(data)[0]!['maxTeams']).toBe(16);
  });

  it('torneio sem qualify não ganha a chave `qualify`', () => {
    const data = save(draftWith([{ ...emptyCategoryDraft('c-1'), name: 'Fem' }]), true);
    expect('qualify' in data).toBeFalse();
    expect(categoriesOf(data).length).toBe(1);
  });
});

describe('qualify · ida e volta pelo wizard', () => {
  it('lê de volta uma categoria só, com o qualify dobrado nela', () => {
    const { draft } = tournamentDraftFromFirestore(asStored(save(draftWith([mainCategory()]))), 't-1');
    expect(draft.categories.length).toBe(1);
    const category = draft.categories[0]!;
    expect(category.id).toBe('main-1');
    expect(category.spots).toBe(12);
    expect(category.qualify).not.toBeNull();
    expect(category.qualify!.categoryId).toBe('q-1');
    expect(category.qualify!.spots).toBe(4);
    expect(category.qualify!.capacity).toBe(16);
    expect(category.qualify!.priceCents).toBe(6000);
    expect(category.qualify!.locked).toBeFalse();
  });

  it('dois qualifies na mesma principal: dobra o de menor chave, o outro vira categoria comum', () => {
    const stored = asStored(save(draftWith([mainCategory()])));
    const extra = { ...categoriesOf(stored).find((c) => c['id'] === 'q-1')!, id: 'q-0', name: 'Outro qualify' };
    const doc = {
      ...stored,
      categories: [...categoriesOf(stored), extra],
      qualify: {
        'q-1': { mainCategoryId: 'main-1', spots: 4, directSpots: 12 },
        'q-0': { mainCategoryId: 'main-1', spots: 2, directSpots: 12 },
      },
    };
    const { draft } = tournamentDraftFromFirestore(doc, 't-1');
    const main = draft.categories.find((c) => c.id === 'main-1')!;
    expect(main.qualify!.categoryId).toBe('q-0');
    expect(main.qualify!.spots).toBe(2);
    expect(draft.categories.map((c) => c.id)).toEqual(['main-1', 'q-1']);
  });

  it('doc com promovidas: vagas diretas = `maxTeams` − promovidas, e regravar não muda `maxTeams`', () => {
    const stored = asStored(save(draftWith([mainCategory()])));
    const categories = categoriesOf(stored).map((c) => (c['id'] === 'main-1' ? { ...c, maxTeams: 16 } : c));
    const doc = {
      ...stored,
      categories,
      qualify: { 'q-1': { mainCategoryId: 'main-1', spots: 4, directSpots: 12, promotedCount: 4, withdrawn: [], promoteAll: false } },
    };
    const { draft } = tournamentDraftFromFirestore(doc, 't-1');
    expect(draft.categories[0]!.spots).toBe(12);
    expect(draft.categories[0]!.qualify!.promotedCount).toBe(4);

    const again = save(draft, true);
    expect(categoriesOf(again)[0]!['maxTeams']).toBe(16);
    const link = (again['qualify'] as Record<string, Record<string, unknown>>)['q-1']!;
    expect(link).toEqual({ mainCategoryId: 'main-1', spots: 4, directSpots: 12 });
  });

  it('chave do qualify publicada trava o qualify', () => {
    const stored = asStored(save(draftWith([mainCategory()])));
    for (const status of ['published', 'completed']) {
      const doc = { ...stored, categoryOps: { 'q-1': { bracketStatus: status } } };
      expect(tournamentDraftFromFirestore(doc, 't-1').draft.categories[0]!.qualify!.locked).withContext(status).toBeTrue();
    }
    const draftDoc = { ...stored, categoryOps: { 'q-1': { bracketStatus: 'draft' } } };
    expect(tournamentDraftFromFirestore(draftDoc, 't-1').draft.categories[0]!.qualify!.locked).toBeFalse();
  });

  it('desligar o qualify tira a categoria e apaga o vínculo na edição', () => {
    const { draft } = tournamentDraftFromFirestore(asStored(save(draftWith([mainCategory()]))), 't-1');
    const off = { ...draft, categories: draft.categories.map((c) => ({ ...c, qualify: null })) };
    const data = save(off, true);
    expect(categoriesOf(data).length).toBe(1);
    const sentinel = (data['qualify'] as Record<string, FieldValue>)['q-1']!;
    expect(sentinel.isEqual(deleteField())).toBeTrue();
  });

  it('na criação nunca manda `deleteField()`, mesmo com qualify carregado que saiu', () => {
    const off = draftWith([mainCategory({ qualify: null })], { loadedQualifyCategoryIds: ['q-1'] });
    expect('qualify' in save(off, false)).toBeFalse();
  });

  it('abrir e salvar um torneio antigo sem qualify não escreve `qualify`', () => {
    const doc = asStored(save(draftWith([{ ...emptyCategoryDraft('c-1'), name: 'Fem' }])));
    const { draft } = tournamentDraftFromFirestore(doc, 't-1');
    expect(draft.categories[0]!.qualify).toBeNull();
    expect('qualify' in save(draft, true)).toBeFalse();
  });
});

describe('qualifyDraftError', () => {
  it('sem qualify não há erro', () => {
    expect(qualifyDraftError(mainCategory({ qualify: null }))).toBeNull();
  });

  it('qualify válido não tem erro', () => {
    expect(qualifyDraftError(mainCategory())).toBeNull();
  });

  it('formato fora dos elegíveis', () => {
    expect(qualifyDraftError(mainCategory({ bracketSystem: 'kingOfCourt' }))).toBe('Qualify não está disponível para este formato.');
  });

  it('menos de 1 vaga via qualify', () => {
    expect(qualifyDraftError(mainCategory({ qualify: { ...QUALIFY, spots: 0 } }))).toBe('Informe ao menos 1 vaga via qualify.');
  });

  it('limite do qualify não maior que as vagas em disputa', () => {
    expect(qualifyDraftError(mainCategory({ qualify: { ...QUALIFY, capacity: 4 } }))).toBe(
      'O limite do qualify precisa ser maior que as vagas em disputa.',
    );
  });

  it('dupla eliminatória com chave principal fora dos tamanhos suportados', () => {
    const category = mainCategory({ bracketSystem: 'doubleElimination', spots: 30, qualify: { ...QUALIFY, capacity: 16 } });
    expect(qualifyDraftError(category)).toBe('Dupla eliminatória aceita de 4 a 32 equipes na chave principal.');
  });

  it('bloqueia a publicação com o erro do qualify', () => {
    const draft = draftWith([mainCategory({ qualify: { ...QUALIFY, spots: 0 } })]);
    expect(publishBlockReasonForUnsupportedBrackets(draft)).toBe('Categoria "Masculino Open": Informe ao menos 1 vaga via qualify.');
    expect(publishBlockReasonForUnsupportedBrackets(draftWith([mainCategory()]))).toBe('');
  });
});

describe('qualify · remover qualify com classificados', () => {
  function loaded(doc: Record<string, unknown>): TournamentCreateDraft {
    return tournamentDraftFromFirestore(doc, 't-1').draft;
  }
  function withoutQualify(draft: TournamentCreateDraft): TournamentCreateDraft {
    return { ...draft, categories: draft.categories.map((c) => ({ ...c, qualify: null })) };
  }
  const stored = () => asStored(save(draftWith([mainCategory()])));

  it('bloqueia desligar um qualify com promovidos', () => {
    const base = stored();
    const draft = loaded({
      ...base,
      qualify: { 'q-1': { mainCategoryId: 'main-1', spots: 4, directSpots: 12, promotedCount: 4 } },
    });
    const off = withoutQualify(draft);
    expect(qualifyRemovalError(off)).toBe('O qualify já tem inscritos.');
    expect(publishBlockReasonForUnsupportedBrackets(off)).toBe('O qualify já tem inscritos.');
    expect(qualifyRemovalError(draft)).toBeNull();
  });

  it('bloqueia apagar a categoria de um qualify com a chave publicada', () => {
    const draft = loaded({ ...stored(), categoryOps: { 'q-1': { bracketStatus: 'published' } } });
    const deleted = { ...draft, categories: [] };
    expect(qualifyRemovalError(deleted)).toBe('O qualify já tem inscritos.');
    expect(publishBlockReasonForUnsupportedBrackets(deleted)).toBe('O qualify já tem inscritos.');
  });

  it('qualify sem chave publicada e sem promovidos sai normalmente', () => {
    const off = withoutQualify(loaded(stored()));
    expect(qualifyRemovalError(off)).toBeNull();
    expect(publishBlockReasonForUnsupportedBrackets(off)).toBe('');
  });
});
