import {
  categoryTeamSize,
  categoryUnitLabel,
  isTeamDispute,
  type TournamentCategoryDraft,
  type TournamentCreateDraft,
} from '../../data/tournament-create.model';

/** Filtro da lista de categorias do passo 3 — o gênero como o organizador lê ("Livre" é a
 *  equipe sem restrição, que no doc fica `mixed`). */
export type CategoryGenderFilter = 'male' | 'female' | 'mixed' | 'free';

const GENDER_FILTER_ORDER: readonly CategoryGenderFilter[] = ['male', 'female', 'mixed', 'free'];

export const GENDER_FILTER_LABEL: Record<CategoryGenderFilter, string> = {
  male: 'Masculino',
  female: 'Feminino',
  mixed: 'Misto',
  free: 'Livre',
};

const GENDER_FILTER_SHORT: Record<CategoryGenderFilter, string> = {
  male: 'Masc',
  female: 'Fem',
  mixed: 'Misto',
  free: 'Livre',
};

/** Uma linha "Sábado, 23/01 · 3 cat. · 60 duplas" do panorama. */
export interface CategoryDaySummary {
  label: string;
  categories: number;
  spots: number;
}

/** Números do painel "Panorama do torneio" do passo de categorias. */
export interface CategoriesPanorama {
  count: number;
  /** "2 Masc · 3 Fem" — só os gêneros presentes, na ordem fixa. */
  genderSplit: string;
  spots: number;
  /** Unidade das vagas somadas: a das categorias quando todas usam a mesma, senão "vagas". */
  unit: string;
  athletes: number;
  revenueCents: number;
  /** Agenda por dia de início; vazio quando nenhuma categoria tem horário próprio. */
  days: CategoryDaySummary[];
  /** Categorias sem horário próprio (seguem a agenda geral) — só conta quando há `days`. */
  unscheduled: CategoryDaySummary | null;
}

const DAY_LABEL = new Intl.DateTimeFormat('pt-BR', { weekday: 'long', day: '2-digit', month: '2-digit' });

export function categoryGenderFilter(c: TournamentCategoryDraft): CategoryGenderFilter {
  return isTeamDispute(c.dispute) && c.genderFree ? 'free' : c.gender;
}

/** Gêneros presentes no rascunho, na ordem fixa — vira a fileira de pílulas do filtro. */
export function categoryGenderFilters(categories: readonly TournamentCategoryDraft[]): CategoryGenderFilter[] {
  const present = new Set(categories.map(categoryGenderFilter));
  return GENDER_FILTER_ORDER.filter((g) => present.has(g));
}

/** Preço que a inscrição cobra de fato: o padrão do torneio ou o próprio da categoria. */
export function categoryEffectivePriceCents(c: TournamentCategoryDraft, defaultPriceCents: number): number {
  return c.useDefaultPrice ? defaultPriceCents : c.priceCents;
}

/** Categoria com preço próprio, diferente do padrão — o card destaca o valor. */
export function categoryHasCustomPrice(c: TournamentCategoryDraft, defaultPriceCents: number): boolean {
  return !c.useDefaultPrice && c.priceCents !== defaultPriceCents;
}

function dayKey(d: Date): string {
  return `${d.getFullYear()}-${d.getMonth()}-${d.getDate()}`;
}

function dayLabel(d: Date): string {
  // "sábado, 23/01" → "Sábado, 23/01"; dias úteis perdem o "-feira" pra caber na linha.
  const label = DAY_LABEL.format(d).replace('-feira', '');
  return label.charAt(0).toUpperCase() + label.slice(1);
}

function daysOf(categories: readonly TournamentCategoryDraft[]): CategoryDaySummary[] {
  const byDay = new Map<string, { date: Date; categories: number; spots: number }>();
  for (const c of categories) {
    if (!c.startsAt) continue;
    const key = dayKey(c.startsAt);
    const day = byDay.get(key) ?? { date: c.startsAt, categories: 0, spots: 0 };
    byDay.set(key, { date: day.date, categories: day.categories + 1, spots: day.spots + c.spots });
  }
  return [...byDay.values()]
    .sort((a, b) => a.date.getTime() - b.date.getTime())
    .map((d) => ({ label: dayLabel(d.date), categories: d.categories, spots: d.spots }));
}

function genderSplitOf(categories: readonly TournamentCategoryDraft[]): string {
  const counts = new Map<CategoryGenderFilter, number>();
  for (const c of categories) {
    const g = categoryGenderFilter(c);
    counts.set(g, (counts.get(g) ?? 0) + 1);
  }
  return GENDER_FILTER_ORDER.filter((g) => counts.has(g))
    .map((g) => `${counts.get(g)} ${GENDER_FILTER_SHORT[g]}`)
    .join(' · ');
}

/** Panorama do passo de categorias. Vagas e receita contam só a chave principal — o qualify
 *  tem preço e capacidade próprios e aparece no construtor de cada categoria. */
export function categoriesPanorama(draft: TournamentCreateDraft): CategoriesPanorama {
  const cats = draft.categories;
  const units = new Set(cats.map(categoryUnitLabel));
  const days = daysOf(cats);
  const unscheduledCats = cats.filter((c) => !c.startsAt);
  return {
    count: cats.length,
    genderSplit: genderSplitOf(cats),
    spots: cats.reduce((sum, c) => sum + c.spots, 0),
    unit: units.size === 1 ? [...units][0] : 'vagas',
    athletes: cats.reduce((sum, c) => sum + c.spots * categoryTeamSize(c), 0),
    revenueCents: cats.reduce((sum, c) => sum + c.spots * categoryEffectivePriceCents(c, draft.defaultPriceCents), 0),
    days,
    unscheduled:
      days.length > 0 && unscheduledCats.length > 0
        ? {
            label: 'Sem horário próprio',
            categories: unscheduledCats.length,
            spots: unscheduledCats.reduce((sum, c) => sum + c.spots, 0),
          }
        : null,
  };
}
