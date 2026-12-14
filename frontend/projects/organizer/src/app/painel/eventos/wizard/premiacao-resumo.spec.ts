import {
  defaultCategoryPrizes,
  emptyCategoryDraft,
  emptyTournamentDraft,
  type TournamentCategoryDraft,
  type TournamentCreateDraft,
} from '../../data/tournament-create.model';
import { categoryPrizeCents, prizeSummary } from './premiacao-resumo';

function draft(patch: Partial<TournamentCreateDraft> = {}): TournamentCreateDraft {
  return { ...emptyTournamentDraft(), ...patch };
}

function category(totalCents: number): TournamentCategoryDraft {
  return { ...emptyCategoryDraft(`cat-${totalCents}`), prizes: defaultCategoryPrizes(totalCents) };
}

describe('categoryPrizeCents', () => {
  it('soma as colocações da categoria', () => {
    expect(categoryPrizeCents(category(175_000))).toBe(175_000);
    expect(categoryPrizeCents(category(0))).toBe(0);
  });
});

describe('prizeSummary', () => {
  it('com premiação em dinheiro: total, categorias premiadas e regras', () => {
    const s = prizeSummary(
      draft({
        sport: 'beachVolleyball',
        cashPrizesEnabled: true,
        categories: [category(175_000), category(300_000), category(0)],
        uniformRequired: true,
        autoTechnicalTimeout: false,
        rankingEnabled: true,
      }),
    );

    expect(s.headline).toContain('4.750,00');
    expect(s.caption).toBe('Premiação total distribuída em 2 categorias');
    expect(s.uniform).toBe('Obrigatório');
    expect(s.technicalTimeout).toBe('Desativado');
    expect(s.technicalTimeoutOn).toBeFalse();
    expect(s.ranking).toBe('Ativo (mín. 10 duplas)');
  });

  it('uma categoria premiada fica no singular; nenhuma ganha aviso', () => {
    expect(prizeSummary(draft({ categories: [category(50_000)] })).caption).toBe('Premiação total distribuída em 1 categoria');
    expect(prizeSummary(draft({ categories: [category(0)] })).caption).toBe('Nenhuma categoria com premiação definida');
  });

  it('sem premiação em dinheiro, o destaque vira troféus e brindes', () => {
    const s = prizeSummary(draft({ cashPrizesEnabled: false, categories: [category(100_000)] }));

    expect(s.cashPrizes).toBeFalse();
    expect(s.headline).toBe('Troféus & brindes');
    expect(s.caption).toBe('Sem premiação em dinheiro');
  });

  it('uniforme opcional, ranking desligado e tempo técnico ligado', () => {
    const s = prizeSummary(draft({ sport: 'beachVolleyball', uniformRequired: false, rankingEnabled: false, autoTechnicalTimeout: true }));

    expect(s.uniform).toBe('Opcional');
    expect(s.ranking).toBe('Não pontua');
    expect(s.technicalTimeout).toBe('Ativado');
    expect(s.technicalTimeoutOn).toBeTrue();
  });

  it('esporte sem tempo técnico automático não mostra a linha', () => {
    const s = prizeSummary(draft({ sport: 'beachTennis', autoTechnicalTimeout: true }));

    expect(s.technicalTimeout).toBeNull();
    expect(s.technicalTimeoutOn).toBeFalse();
  });
});
