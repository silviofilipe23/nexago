import type { RankedClient } from './ranked-client.model';

/** Ordenação da tabela "Todos os clientes". `score` é a ordem do ranking (jogos, depois gasto). */
export type RankingSort = 'score' | 'spend' | 'name';

export const RANKING_SORT_LABEL: Record<RankingSort, string> = {
  score: 'Jogos + Gasto',
  spend: 'Maior gasto',
  name: 'Nome A–Z',
};

export const RANKING_SORT_KICKER: Record<RankingSort, string> = {
  score: 'Ordenado por jogos + gasto',
  spend: 'Ordenado por maior gasto',
  name: 'Ordenado por nome',
};

/** Cliente com a posição fixa no ranking: buscar ou reordenar a tabela não muda o "#". */
export interface RankingRow {
  rank: number;
  client: RankedClient;
  /** 0–100: média de jogos e gasto, cada um relativo ao maior da arena. */
  score: number;
}

function normalize(text: string): string {
  return text
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '')
    .toLowerCase()
    .trim();
}

/** `clients` chega na ordem do ranking (`fetchRankedClients`). */
export function buildRankingRows(clients: readonly RankedClient[]): RankingRow[] {
  const maxGames = Math.max(1, ...clients.map((c) => c.games));
  const maxSpend = Math.max(1, ...clients.map((c) => c.spend));
  return clients.map((client, i) => ({
    rank: i + 1,
    client,
    score: Math.round(((client.games / maxGames + client.spend / maxSpend) / 2) * 100),
  }));
}

/** Busca por nome (sem acento, sem caixa) e ordena — sem mexer na lista recebida. */
export function filterAndSortRows(rows: readonly RankingRow[], query: string, sort: RankingSort): RankingRow[] {
  const q = normalize(query);
  const filtered = q ? rows.filter((r) => normalize(r.client.name).includes(q)) : [...rows];
  switch (sort) {
    case 'spend':
      return filtered.sort((a, b) => b.client.spend - a.client.spend || a.rank - b.rank);
    case 'name':
      return filtered.sort((a, b) => a.client.name.localeCompare(b.client.name, 'pt-BR'));
    default:
      return filtered.sort((a, b) => a.rank - b.rank);
  }
}
