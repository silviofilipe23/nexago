import { tournamentCoverOrDefault } from '@nexago/tournament-covers';
import {
  canContinueFromStep,
  isValidForPublish,
  sportFirestoreValue,
  totalPrizeCents,
  totalSpots,
  TOURNAMENT_CREATE_STEPS,
  type TournamentCreateDraft,
} from '../../data/tournament-create.model';
import { periodLabel } from './local-resumo';

/** Coluna fixa do passo "Revisão": o cartão do torneio como vai ao ar. */
export interface ReviewSummary {
  /** Capa enviada, senão a arte do esporte; `null` vira gradiente. */
  coverUrl: string | null;
  visibility: string;
  /** Tudo que a publicação exige está preenchido. */
  ready: boolean;
  kicker: string;
  title: string;
  place: string;
  categories: string;
  prize: string;
  cashPrizes: boolean;
  teams: string;
  stepsDone: number;
  stepsTotal: number;
}

const BRL = new Intl.NumberFormat('pt-BR', { style: 'currency', currency: 'BRL' });
const DAY = new Intl.DateTimeFormat('pt-BR', { day: '2-digit', month: '2-digit', year: 'numeric' });
const DAY_TIME = new Intl.DateTimeFormat('pt-BR', { day: '2-digit', month: '2-digit', year: 'numeric', hour: '2-digit', minute: '2-digit' });

/** "23/01/2027" no checklist; sem data, "a definir". */
export function reviewDay(date: Date | null): string {
  return date ? DAY.format(date) : 'a definir';
}

/** "13/12/2026, 20:13" no checklist; sem data, "a definir". */
export function reviewDayTime(date: Date | null): string {
  return date ? DAY_TIME.format(date) : 'a definir';
}

function plural(n: number, one: string, many: string): string {
  return `${n} ${n === 1 ? one : many}`;
}

/** "5 categorias · 108 vagas" — o que o checklist e o cartão mostram. */
export function categoriesLabel(d: TournamentCreateDraft): string {
  return `${plural(d.categories.length, 'categoria', 'categorias')} · ${plural(totalSpots(d), 'vaga', 'vagas')}`;
}

/** Passos completos para o selo do checklist. A revisão conta quando tudo pode ir ao ar. */
export function completedSteps(d: TournamentCreateDraft): number {
  return TOURNAMENT_CREATE_STEPS.filter((step) => (step === 'review' ? isValidForPublish(d) : canContinueFromStep(d, step))).length;
}

/** `publishedEdit`: editando torneio já publicado — o CTA salva, não publica. */
export function reviewSummary(d: TournamentCreateDraft, coverUrl: string | null, publishedEdit: boolean): ReviewSummary {
  const ready = isValidForPublish(d);
  const arena = d.locationName.trim();
  return {
    coverUrl: tournamentCoverOrDefault(coverUrl, sportFirestoreValue(d)),
    visibility: d.visibility === 'linkOnly' ? 'Por link' : 'Público',
    ready,
    kicker: !ready ? 'Falta ajustar' : publishedEdit ? 'Pronto para salvar' : 'Pronto para publicar',
    title: d.name.trim() || 'Torneio sem nome',
    place: [arena, d.startAt ? periodLabel(d.startAt, d.endAt) : ''].filter(Boolean).join(' · ') || 'Local e datas a definir',
    categories: categoriesLabel(d),
    prize: d.cashPrizesEnabled ? BRL.format(totalPrizeCents(d) / 100) : 'Troféus & brindes',
    cashPrizes: d.cashPrizesEnabled,
    teams: d.enrolledTeamsVisible ? 'Sim (lista pública)' : 'Oculta (só contagem)',
    stepsDone: completedSteps(d),
    stepsTotal: TOURNAMENT_CREATE_STEPS.length,
  };
}
