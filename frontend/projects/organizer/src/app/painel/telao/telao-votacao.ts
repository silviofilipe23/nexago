/** Rotação do telão da votação (T1): uma categoria por vez, trocando a cada `slotMs`. */

export const TELAO_VOTING_SLOT_MS = 20_000;

/** Categoria exibida agora: índice pelo relógio, na ordem recebida (estável). `null` = nada aberto. */
export function telaoVotingCategory(nowMs: number, openCategoryIds: readonly string[], slotMs = TELAO_VOTING_SLOT_MS): string | null {
  if (openCategoryIds.length === 0) return null;
  const slot = Math.floor(nowMs / slotMs);
  return openCategoryIds[slot % openCategoryIds.length] ?? null;
}

/** Ids em `open`/`final_stretch`, na ordem das categorias do torneio. */
export function telaoVotingOpenIds(
  categoryOrder: readonly string[],
  standings: Readonly<Record<string, { phase: string }>>,
): string[] {
  return categoryOrder.filter((id) => {
    const phase = standings[id]?.phase;
    return phase === 'open' || phase === 'final_stretch';
  });
}

const DEFAULT_TELAO_TITLE = 'Vote no melhor jogador da competição';

/** Título do telão a partir do `awardLabel` do standings: "jogadora" nas femininas; nome próprio
 *  do organizador (gênero desconhecido) fica neutro; sem rótulo, o texto padrão. */
export function telaoVotingTitle(awardLabel: string): string {
  const label = awardLabel.trim();
  if (!label) return DEFAULT_TELAO_TITLE;
  const lower = label.charAt(0).toLowerCase() + label.slice(1);
  if (/\bjogadora\b/i.test(label)) return `Vote na ${lower}`;
  if (/\bjogador\b/i.test(label)) return `Vote no ${lower}`;
  return `Vote: ${label}`;
}
