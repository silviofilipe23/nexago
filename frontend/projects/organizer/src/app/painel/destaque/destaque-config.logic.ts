import { friendlyPrizeDrawError } from '../data/prize-draw-errors';
import type { VotingPhase } from '../data/tournament-voting';
import type { OrganizerTournament, OrganizerTournamentCategory } from '../data/tournament.model';

export const DEFAULT_AWARD_NAME = 'Melhor jogador da competição';
export const FEMALE_AWARD_NAME = 'Melhor jogadora da competição';

const SAVE_FALLBACK = 'Não foi possível salvar a votação. Tente de novo em instantes.';

const BY_REASON: Record<string, string> = {
  flag_off: 'A votação do destaque ainda não está disponível.',
  voting_disabled: 'A votação do destaque está desligada neste torneio.',
};

/** Categorias elegíveis: as que não são qualify (o qualify não tem destaque). */
export function votableCategories(t: Pick<OrganizerTournament, 'categories' | 'qualifyLinks'>): OrganizerTournamentCategory[] {
  const qualifyIds = new Set(t.qualifyLinks.map((l) => l.qualifyCategoryId));
  return t.categories.filter((c) => !qualifyIds.has(c.id));
}

/** Fases em que o servidor não aceita mais edição (nem reabre). */
export function isLockedPhase(phase: VotingPhase | undefined): boolean {
  return phase === 'closed' || phase === 'announced' || phase === 'cancelled';
}

/** Desligar nessas fases cancela de vez a votação da categoria. */
export function isActivePhase(phase: VotingPhase | undefined): boolean {
  return phase === 'open' || phase === 'final_stretch';
}

/** Texto amigável do erro da callable: motivo conhecido primeiro, nunca o erro cru. */
export function friendlyVotingError(error: unknown): string {
  const details = (error as { details?: { reason?: unknown } } | null)?.details;
  const reason = typeof details?.reason === 'string' ? details.reason : '';
  return BY_REASON[reason] ?? friendlyPrizeDrawError(error, SAVE_FALLBACK);
}
