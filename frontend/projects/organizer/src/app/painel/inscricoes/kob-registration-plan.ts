import type { KobBracketConfig } from '../data/kob';
import { isKingOfBeachCategory } from '../data/kob-category';
import { DEFAULT_KOB_CONFIG } from '../data/tournament-create.model';

type WithFormat = { bracketFormat: string | null };

export interface KobRegistrationPlan {
  paid: number;
  planned: number;
  /** "2 grupos de 4 atletas". */
  groups: string;
  hint: string;
}

const athletes = (n: number): string => `${n} ${n === 1 ? 'atleta' : 'atletas'}`;

function hintFor(missing: number): string {
  if (missing === 0) return 'Plano completo.';
  if (missing < 0) return `${athletes(-missing)} além do plano: ajuste os grupos ao gerar.`;
  return `${missing === 1 ? 'Falta' : 'Faltam'} ${athletes(missing)} para fechar o plano.`;
}

/** Atletas pagas contra o plano do cadastro (grupos × atletas). */
export function kobRegistrationPlan(config: KobBracketConfig | null | undefined, paid: number): KobRegistrationPlan {
  const { groupCount, groupSize } = config ?? DEFAULT_KOB_CONFIG;
  const planned = groupCount * groupSize;
  return {
    paid,
    planned,
    groups: `${groupCount} ${groupCount === 1 ? 'grupo' : 'grupos'} de ${athletes(groupSize)}`,
    hint: hintFor(planned - paid),
  };
}

/** A tela fala de atletas quando a categoria em foco é do formato; sem foco, quando todas são. */
export function isAthleteList(categories: readonly WithFormat[], focused: WithFormat | null): boolean {
  if (focused) return isKingOfBeachCategory(focused);
  return categories.length > 0 && categories.every(isKingOfBeachCategory);
}
