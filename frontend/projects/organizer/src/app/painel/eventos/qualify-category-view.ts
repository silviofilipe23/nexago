import type { QualifyLink } from '../data/qualify-link';

export interface CategoryRow<C> {
  category: C;
  qualify: C | null;
  qualifySpots: number | null;
}

/**
 * Principais na ordem original, cada uma com o qualify aninhado; qualify nunca aparece solto.
 * Categoria que é qualify de um vínculo cuja principal não está na lista continua como linha
 * normal (senão sumiria da tela).
 */
export function nestQualifyCategories<C extends { id: string }>(
  categories: readonly C[],
  links: readonly QualifyLink[],
): CategoryRow<C>[] {
  const ids = new Set(categories.map((c) => c.id));
  const byMain = new Map<string, QualifyLink>();
  for (const l of links) {
    if (ids.has(l.qualifyCategoryId) && ids.has(l.mainCategoryId)) byMain.set(l.mainCategoryId, l);
  }
  const nestedIds = new Set([...byMain.values()].map((l) => l.qualifyCategoryId));

  return categories
    .filter((c) => !nestedIds.has(c.id))
    .map((category) => {
      const l = byMain.get(category.id);
      const qualify = l ? (categories.find((c) => c.id === l.qualifyCategoryId) ?? null) : null;
      return { category, qualify, qualifySpots: qualify && l ? l.spots : null };
    });
}

export type MainDrawGate =
  | { state: 'none' }
  | { state: 'waiting'; spots: number }
  | { state: 'ready'; promoted: number };

/** O sorteio da principal só abre depois que o qualify terminou (`bracketStatus: completed`). */
export function mainDrawGate(link: QualifyLink | null, qualifyBracketStatus: string | null): MainDrawGate {
  if (!link) return { state: 'none' };
  if (qualifyBracketStatus === 'completed') return { state: 'ready', promoted: link.promotedCount };
  return { state: 'waiting', spots: link.spots };
}

export const DRAW_WAITING_TITLE = 'Disponível quando o qualify terminar';

/** Mesma mensagem do `qualify_pending` do servidor (`functions/src/qualify-guards.ts`). */
export const QUALIFY_PENDING_MESSAGE = 'Aguardando o fim do qualify para sortear a chave principal.';

/**
 * O que dizer depois de "Classificar" na chave do qualify, quando a sincronização não levou
 * ninguém: qualify sem resultado final, ou principal já publicada (o servidor não mexe nela e
 * marca `qualifyDrift`). `null` quando classificou normalmente.
 */
export function promoteOutcomeMessage(result: { decided: boolean; drift: boolean }): string | null {
  if (result.drift) return 'A chave principal já foi publicada. Confira os classificados.';
  if (!result.decided) return 'O qualify ainda não terminou.';
  return null;
}
