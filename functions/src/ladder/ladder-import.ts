/**
 * Ranking Escada: ordem da lista inicial (puro).
 *
 * "Na rodada inicial, novos jogadores entram embaixo da última posição de sua
 * categoria": quem vem da lista do ano anterior mantém a ordem importada, e o
 * novato de abertura entra logo depois do último veterano da categoria dele.
 * Sem veterano da categoria, entra depois do último veterano das categorias
 * mais fortes.
 */

export interface ImportedRow {
  readonly id: string;
  readonly category: string;
  readonly newcomer: boolean;
}

export function initialOrder(rows: readonly ImportedRow[], categories: readonly string[]): string[] {
  const rank = (category: string) => {
    const i = categories.indexOf(category);
    return i < 0 ? categories.length : i;
  };
  const order: ImportedRow[] = rows.filter((r) => !r.newcomer);
  const newcomers = rows.filter((r) => r.newcomer);
  for (const row of newcomers) {
    const lastSame = order.map((p) => p.category).lastIndexOf(row.category);
    let insertAt = lastSame + 1;
    if (lastSame < 0) {
      order.forEach((placed, i) => {
        if (rank(placed.category) < rank(row.category)) insertAt = i + 1;
      });
    }
    order.splice(insertAt, 0, row);
  }
  return order.map((r) => r.id);
}
