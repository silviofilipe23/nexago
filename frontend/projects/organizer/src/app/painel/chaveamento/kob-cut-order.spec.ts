import { kobQualifiers, type KobGroupTable, type KobRow } from '@nexago/king-of-beach';
import { kobIsAllowedOrder, kobMisplacedAthlete, kobRespectsTies } from './kob-cut-order';

const row = (teamId: string, wins: number): KobRow => ({ teamId, played: 3, wins, losses: 3 - wins, points: wins * 3, scored: 0, conceded: 0, balance: 0 });
/** A 4ª desistiu antes do primeiro jogo: as três primeiras empatam em tudo. */
const deadGroup = (id: string): KobGroupTable => {
  const ids = [1, 2, 3, 4].map((n) => `${id.toLowerCase()}${n}`);
  return { groupId: id, order: ids, rows: ids.map((teamId, i) => row(teamId, i === 3 ? 0 : 2)) };
};

describe('ordem no empate do corte', () => {
  const tables = [deadGroup('A'), deadGroup('B')];
  const cut = kobQualifiers(tables, 4);
  const allowed = (order: string[]) => kobIsAllowedOrder(order, tables, cut);

  it('2 grupos de 4, passam 4, três empatadas em cada: a sugestão vale e duas do mesmo grupo na frente não', () => {
    expect(cut.qualified).toEqual(['a1', 'b1', 'a2', 'b2']);
    expect(allowed(['a1', 'b1', 'a2', 'b2'])).toBeTrue();
    expect(kobRespectsTies(['a1', 'a2', 'b1', 'b2'], cut.qualified, cut.cutTies)).toBeTrue();
    expect(allowed(['a1', 'a2', 'b1', 'b2'])).toBeFalse();
  });

  it('das 360 ordens de quatro das seis empatadas, valem as 144 que o servidor aceita', () => {
    const pickings = (ids: string[], size: number): string[][] =>
      size === 0 ? [[]] : ids.flatMap((id) => pickings(ids.filter((other) => other !== id), size - 1).map((rest) => [id, ...rest]));
    const all = pickings(cut.cutTies[0]!, 4);
    expect(all.length).toBe(360);
    expect(all.filter(allowed).length).toBe(144);
  });

  it('aponta quem está fora do lugar', () => {
    expect(kobMisplacedAthlete(['b3', 'a2', 'a1', 'b1'], cut.qualified, tables)).toBeNull();
    expect(kobMisplacedAthlete(['a1', 'a2', 'b1', 'b2'], cut.qualified, tables)).toBe('a2');
    expect(kobMisplacedAthlete(['a4', 'b1', 'a2', 'b2'], cut.qualified, tables)).toBe('a4');
  });

  it('entre grupos, só vale trocar com quem tem a mesma média por jogo', () => {
    const better: KobGroupTable = { ...tables[1]!, rows: tables[1]!.rows.map((r) => ({ ...r, scored: r.teamId === 'b4' ? 0 : 9 })) };
    expect(kobMisplacedAthlete(['a1', 'b1', 'b2', 'a2'], ['b1', 'a1', 'b2', 'a2'], [tables[0]!, better])).toBe('a1');
  });
});
