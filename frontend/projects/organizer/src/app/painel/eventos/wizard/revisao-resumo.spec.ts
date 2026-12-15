import {
  defaultCategoryPrizes,
  emptyCategoryDraft,
  emptyTournamentDraft,
  type TournamentCreateDraft,
} from '../../data/tournament-create.model';
import { categoriesLabel, completedSteps, reviewDay, reviewDayTime, reviewSummary } from './revisao-resumo';

function draft(patch: Partial<TournamentCreateDraft> = {}): TournamentCreateDraft {
  return { ...emptyTournamentDraft(), ...patch };
}

/** Rascunho que passa em todos os passos: dá pra publicar. */
function readyDraft(patch: Partial<TournamentCreateDraft> = {}): TournamentCreateDraft {
  return draft({
    name: 'Copa VH de Vôlei de Praia 2027',
    locationName: 'Vegeton Beach Club',
    city: 'Aparecida de Goiânia',
    state: 'GO',
    startAt: new Date(2027, 0, 23),
    endAt: new Date(2027, 0, 24),
    courtsCount: 4,
    registrationOpensAt: new Date(2026, 11, 13, 20, 13),
    registrationClosesAt: new Date(2027, 0, 20, 10, 0),
    categories: [{ ...emptyCategoryDraft('c1'), spots: 16, prizes: defaultCategoryPrizes(300_000) }],
    cashPrizesEnabled: true,
    ...patch,
  });
}

describe('categoriesLabel', () => {
  it('flexiona categoria e vaga', () => {
    expect(categoriesLabel(draft({ categories: [{ ...emptyCategoryDraft('c1'), spots: 1 }] }))).toBe('1 categoria · 1 vaga');
    expect(
      categoriesLabel(draft({ categories: [{ ...emptyCategoryDraft('c1'), spots: 16 }, { ...emptyCategoryDraft('c2'), spots: 8 }] })),
    ).toBe('2 categorias · 24 vagas');
  });
});

describe('reviewDay / reviewDayTime', () => {
  it('formata em pt-BR e cai em "a definir" sem data', () => {
    expect(reviewDay(new Date(2027, 0, 23))).toBe('23/01/2027');
    expect(reviewDayTime(new Date(2026, 11, 13, 20, 13))).toBe('13/12/2026, 20:13');
    expect(reviewDay(null)).toBe('a definir');
    expect(reviewDayTime(null)).toBe('a definir');
  });
});

describe('completedSteps', () => {
  it('conta os 6 passos quando o torneio pode ir ao ar', () => {
    expect(completedSteps(readyDraft())).toBe(6);
  });

  it('sem nome nem local, identidade, local e revisão ficam pendentes', () => {
    expect(completedSteps(readyDraft({ name: '', locationName: '' }))).toBe(3);
  });
});

describe('reviewSummary', () => {
  it('pronto: visibilidade, arena e período, categorias, premiação e equipes', () => {
    const s = reviewSummary(readyDraft(), null, false);

    expect(s.ready).toBeTrue();
    expect(s.kicker).toBe('Pronto para publicar');
    expect(s.visibility).toBe('Público');
    expect(s.title).toBe('Copa VH de Vôlei de Praia 2027');
    expect(s.place).toBe('Vegeton Beach Club · 23/01 → 24/01/2027');
    expect(s.categories).toBe('1 categoria · 16 vagas');
    expect(s.prize).toContain('3.000,00');
    expect(s.cashPrizes).toBeTrue();
    expect(s.teams).toBe('Sim (lista pública)');
    expect(s.stepsDone).toBe(s.stepsTotal);
  });

  it('torneio já publicado em edição salva em vez de publicar', () => {
    expect(reviewSummary(readyDraft(), null, true).kicker).toBe('Pronto para salvar');
  });

  it('por link, sem premiação em dinheiro e lista de equipes oculta', () => {
    const s = reviewSummary(readyDraft({ visibility: 'linkOnly', cashPrizesEnabled: false, enrolledTeamsVisible: false }), null, false);

    expect(s.visibility).toBe('Por link');
    expect(s.prize).toBe('Troféus & brindes');
    expect(s.cashPrizes).toBeFalse();
    expect(s.teams).toBe('Oculta (só contagem)');
  });

  it('faltando dados, avisa e cai nos textos de reserva', () => {
    const s = reviewSummary(draft(), null, false);

    expect(s.ready).toBeFalse();
    expect(s.kicker).toBe('Falta ajustar');
    expect(s.title).toBe('Torneio sem nome');
    expect(s.place).toBe('Local e datas a definir');
  });
});
