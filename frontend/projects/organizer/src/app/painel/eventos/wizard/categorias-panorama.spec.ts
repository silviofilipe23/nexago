import {
  emptyCategoryDraft,
  emptyTournamentDraft,
  type TournamentCategoryDraft,
  type TournamentCreateDraft,
} from '../../data/tournament-create.model';
import {
  categoriesPanorama,
  categoryGenderFilter,
  categoryGenderFilters,
  categoryHasCustomPrice,
} from './categorias-panorama';

let seq = 0;
function category(patch: Partial<TournamentCategoryDraft> = {}): TournamentCategoryDraft {
  seq += 1;
  return { ...emptyCategoryDraft(`c${seq}`), ...patch };
}

function draft(categories: TournamentCategoryDraft[], defaultPriceCents = 19000): TournamentCreateDraft {
  return { ...emptyTournamentDraft(), defaultPriceCents, categories };
}

// Sábado 23/01/2027 e domingo 24/01/2027, horário local.
const SAT = new Date(2027, 0, 23, 8, 30);
const SAT_AFTERNOON = new Date(2027, 0, 23, 16, 0);
const SUN = new Date(2027, 0, 24, 8, 30);

describe('categoriesPanorama', () => {
  it('soma categorias, vagas, atletas e receita pelo preço efetivo', () => {
    const d = draft([
      category({ gender: 'male', spots: 24, useDefaultPrice: false, priceCents: 17000 }),
      category({ gender: 'female', spots: 24, useDefaultPrice: false, priceCents: 17000 }),
      category({ gender: 'male', spots: 24 }),
      category({ gender: 'female', spots: 24 }),
      category({ gender: 'female', spots: 12 }),
    ]);

    const p = categoriesPanorama(d);

    expect(p.count).toBe(5);
    expect(p.genderSplit).toBe('2 Masc · 3 Fem');
    expect(p.spots).toBe(108);
    expect(p.unit).toBe('duplas');
    expect(p.athletes).toBe(216);
    expect(p.revenueCents).toBe(1_956_000);
  });

  it('agrupa a agenda por dia de início, em ordem', () => {
    const d = draft([
      category({ spots: 24, startsAt: SUN }),
      category({ spots: 24, startsAt: SAT }),
      category({ spots: 12, startsAt: SAT_AFTERNOON }),
    ]);

    const p = categoriesPanorama(d);

    expect(p.days).toEqual([
      { label: 'Sábado, 23/01', categories: 2, spots: 36 },
      { label: 'Domingo, 24/01', categories: 1, spots: 24 },
    ]);
    expect(p.unscheduled).toBeNull();
  });

  it('conta à parte as categorias sem horário próprio quando outras têm', () => {
    const p = categoriesPanorama(draft([category({ spots: 24, startsAt: SAT }), category({ spots: 16 })]));

    expect(p.unscheduled).toEqual({ label: 'Sem horário próprio', categories: 1, spots: 16 });
  });

  it('sem nenhum horário próprio não monta agenda', () => {
    const p = categoriesPanorama(draft([category(), category()]));

    expect(p.days).toEqual([]);
    expect(p.unscheduled).toBeNull();
  });

  it('usa "vagas" quando as categorias misturam unidades', () => {
    const p = categoriesPanorama(draft([category({ spots: 16 }), category({ dispute: 'trio', spots: 8 })]));

    expect(p.unit).toBe('vagas');
    expect(p.athletes).toBe(16 * 2 + 8 * 3);
  });
});

describe('filtro por gênero', () => {
  it('equipe sem restrição vira "Livre", não o misto legado', () => {
    expect(categoryGenderFilter(category({ dispute: 'trio', gender: 'mixed', genderFree: true }))).toBe('free');
    expect(categoryGenderFilter(category({ dispute: 'dupla', gender: 'mixed' }))).toBe('mixed');
  });

  it('lista só os gêneros presentes, na ordem fixa', () => {
    const filters = categoryGenderFilters([category({ gender: 'female' }), category({ gender: 'mixed' }), category({ gender: 'female' })]);

    expect(filters).toEqual(['female', 'mixed']);
  });
});

describe('categoryHasCustomPrice', () => {
  it('destaca só preço próprio diferente do padrão', () => {
    expect(categoryHasCustomPrice(category({ useDefaultPrice: false, priceCents: 17000 }), 19000)).toBeTrue();
    expect(categoryHasCustomPrice(category({ useDefaultPrice: false, priceCents: 19000 }), 19000)).toBeFalse();
    expect(categoryHasCustomPrice(category({ useDefaultPrice: true, priceCents: 17000 }), 19000)).toBeFalse();
  });
});
