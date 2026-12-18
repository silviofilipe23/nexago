/** Regras puras da listagem "Meus eventos" — busca por nome e os textos de contagem. */

const DIACRITICS = /[̀-ͯ]/g;

/** Minúsculo e sem acento: "Goiânia" casa com "goiania", e vice-versa. */
export function normalizeSearch(text: string): string {
  return text.normalize('NFD').replace(DIACRITICS, '').toLowerCase().trim();
}

/** Busca por trecho do nome; termo vazio casa com tudo. */
export function matchesEventName(name: string, query: string): boolean {
  const q = normalizeSearch(query);
  return q === '' || normalizeSearch(name).includes(q);
}

export function eventCountLabel(count: number): string {
  return count === 1 ? '1 evento' : `${count} eventos`;
}

/** Soma dos inscritos conhecidos. A contagem por torneio tem teto (e pode falhar), então um
 *  torneio sem número vira "+" no fim: o total é piso, não exato, e não pode se passar por exato. */
export function inscritosLabel(counts: readonly (number | null)[]): string {
  const total = counts.reduce<number>((sum, c) => sum + (c ?? 0), 0);
  const partial = counts.some((c) => c == null);
  const noun = total === 1 && !partial ? 'inscrito' : 'inscritos';
  return `${total}${partial ? '+' : ''} ${noun}`;
}
