import type { RankedClient } from './ranked-client.model';
import { buildRankingRows, filterAndSortRows } from './ranking-view';

function client(id: string, name: string, games: number, spend: number): RankedClient {
  return { id, name, initials: '', photoUrl: null, games, spend, attendance: null, memberSinceLabel: '—', history: [] };
}

const clients = [client('a', 'Rodrigo', 10, 400), client('b', 'Lara', 6, 800), client('c', 'Ângela', 2, 100)];

describe('buildRankingRows', () => {
  it('numera na ordem recebida e pontua jogos e gasto relativos ao maior', () => {
    const rows = buildRankingRows(clients);
    expect(rows.map((r) => r.rank)).toEqual([1, 2, 3]);
    expect(rows[0]!.score).toBe(75); // (10/10 + 400/800) / 2
    expect(rows[1]!.score).toBe(80); // (6/10 + 800/800) / 2
  });

  it('arena sem jogos nem gasto não divide por zero', () => {
    expect(buildRankingRows([client('x', 'X', 0, 0)])[0]!.score).toBe(0);
  });
});

describe('filterAndSortRows', () => {
  const rows = buildRankingRows(clients);

  it('busca ignora acento e caixa e mantém a posição do ranking', () => {
    const result = filterAndSortRows(rows, 'angela', 'score');
    expect(result.map((r) => [r.client.name, r.rank])).toEqual([['Ângela', 3]]);
  });

  it('ordena por maior gasto', () => {
    expect(filterAndSortRows(rows, '', 'spend').map((r) => r.client.id)).toEqual(['b', 'a', 'c']);
  });

  it('ordena por nome A–Z', () => {
    expect(filterAndSortRows(rows, '', 'name').map((r) => r.client.name)).toEqual(['Ângela', 'Lara', 'Rodrigo']);
  });

  it('não altera a lista original', () => {
    filterAndSortRows(rows, '', 'name');
    expect(rows.map((r) => r.rank)).toEqual([1, 2, 3]);
  });
});
