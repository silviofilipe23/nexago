/** Rei/Rainha da Praia na categoria: o plano do cadastro e os retratos que o servidor grava, lidos
 *  pelo mesmo módulo do portal do atleta. */

import { KING_OF_BEACH_FORMAT } from '@nexago/king-of-beach';

export { KING_OF_BEACH_FORMAT, kobCategoryOpsFrom, kobConfigFromRaw } from '@nexago/king-of-beach';
export type { KobBuiltStage, KobCategoryOps, KobFinalSnapshot, KobGroupRoster } from '@nexago/king-of-beach';

export function isKingOfBeachCategory(category: { bracketFormat: string | null } | null | undefined): boolean {
  return category?.bracketFormat === KING_OF_BEACH_FORMAT;
}
