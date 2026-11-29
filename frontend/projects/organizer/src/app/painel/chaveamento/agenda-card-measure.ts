/** Mede quanto de altura o CONTEÚDO de cada card da grade pede — horário, equipes e meta no
 *  layout normal. É o que a escala do eixo usa pra dar a cada partida curta exatamente a
 *  altura em que o card dela cabe inteiro: nome que quebra em 2 ou 3 linhas pede mais,
 *  nome curto pede menos, e ninguém estica a jornada além do necessário.
 *
 *  A medida não depende da altura que o card tem agora (os filhos não encolhem), só da
 *  largura da coluna e do texto — então dar a altura pedida não muda a próxima medida. */

/** Atributo que identifica o card medido. */
export const AGENDA_CARD_KEY_ATTR = 'data-card-key';

export function measureCardHeights(root: HTMLElement): Map<string, number> {
  const heights = new Map<string, number>();
  for (const card of Array.from(root.querySelectorAll<HTMLElement>(`[${AGENDA_CARD_KEY_ATTR}]`))) {
    const key = card.getAttribute(AGENDA_CARD_KEY_ATTR);
    const last = card.lastElementChild;
    if (!key || !last) continue;
    const paddingBottom = parseFloat(getComputedStyle(card).paddingBottom) || 0;
    const content = last.getBoundingClientRect().bottom - card.getBoundingClientRect().top + paddingBottom;
    if (content > 0) heights.set(key, Math.ceil(content));
  }
  return heights;
}

export function sameHeights(a: ReadonlyMap<string, number>, b: ReadonlyMap<string, number>): boolean {
  if (a.size !== b.size) return false;
  for (const [key, value] of a) if (b.get(key) !== value) return false;
  return true;
}
