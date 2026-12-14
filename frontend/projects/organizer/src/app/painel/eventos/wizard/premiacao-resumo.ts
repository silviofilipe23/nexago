import {
  autoTechnicalTimeoutAvailable,
  totalPrizeCents,
  type TournamentCategoryDraft,
  type TournamentCreateDraft,
} from '../../data/tournament-create.model';

/** Coluna fixa do passo "Premiação, regulamento & ranking". */
export interface PrizeSummary {
  cashPrizes: boolean;
  /** Total em R$ (ou "Troféus & brindes" sem premiação em dinheiro). */
  headline: string;
  caption: string;
  uniform: string;
  uniformRequired: boolean;
  /** `null` quando o esporte não tem tempo técnico automático (só vôlei de praia tem). */
  technicalTimeout: string | null;
  technicalTimeoutOn: boolean;
  ranking: string;
  rankingOn: boolean;
}

const BRL = new Intl.NumberFormat('pt-BR', { style: 'currency', currency: 'BRL' });

/** Mínimo de duplas pagas para a categoria pontuar no ranking (regra do desafio). */
export const RANKING_MIN_PAID_TEAMS = 10;

export function categoryPrizeCents(c: TournamentCategoryDraft): number {
  return c.prizes.reduce((sum, p) => sum + p.valueCents, 0);
}

function prizeCaption(d: TournamentCreateDraft): string {
  const n = d.categories.filter((c) => categoryPrizeCents(c) > 0).length;
  if (n === 0) return 'Nenhuma categoria com premiação definida';
  return `Premiação total distribuída em ${n} ${n === 1 ? 'categoria' : 'categorias'}`;
}

export function prizeSummary(d: TournamentCreateDraft): PrizeSummary {
  const timeoutOffered = autoTechnicalTimeoutAvailable(d);
  return {
    cashPrizes: d.cashPrizesEnabled,
    headline: d.cashPrizesEnabled ? BRL.format(totalPrizeCents(d) / 100) : 'Troféus & brindes',
    caption: d.cashPrizesEnabled ? prizeCaption(d) : 'Sem premiação em dinheiro',
    uniform: d.uniformRequired ? 'Obrigatório' : 'Opcional',
    uniformRequired: d.uniformRequired,
    technicalTimeout: timeoutOffered ? (d.autoTechnicalTimeout ? 'Ativado' : 'Desativado') : null,
    technicalTimeoutOn: timeoutOffered && d.autoTechnicalTimeout,
    ranking: d.rankingEnabled ? `Ativo (mín. ${RANKING_MIN_PAID_TEAMS} duplas)` : 'Não pontua',
    rankingOn: d.rankingEnabled,
  };
}
