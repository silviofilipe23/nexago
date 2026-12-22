import { compareAcrossGroups, kobTiedClusters, type KobGroupTable, type KobRow } from '@nexago/king-of-beach';

/** Que ordens o organizador pode confirmar num empate da linha de corte. Puro. Cópia de
 *  `respectsTies`/`isReachable`/`isAllowedOrder` de `functions/src/king-of-beach-stages.ts`,
 *  que é quem decide de verdade: mudou lá, muda aqui. */

/** O corte de uma fase segundo as tabelas dela. */
export interface KobCut {
  tables: KobGroupTable[];
  /** Quem passa pela tabela, em ordem, antes de qualquer confirmação. */
  proposed: string[];
  /** Empates que atravessam a linha de corte; vazio enquanto a fase não termina. */
  ties: string[][];
}

/** Uma colocação de um grupo. Quem a ocupa pode mudar dentro do empate do grupo. */
interface Seat {
  readonly table: KobGroupTable;
  readonly level: number;
}

function seatOf(teamId: string, tables: readonly KobGroupTable[]): Seat | null {
  const table = tables.find(({ order }) => order.includes(teamId));
  return table ? { table, level: table.order.indexOf(teamId) } : null;
}

const holderOf = ({ table, level }: Seat): string | undefined => table.order[level];

function rowAt(seat: Seat): KobRow | undefined {
  return seat.table.rows.find((row) => row.teamId === holderOf(seat));
}

function isTiedInGroup(table: KobGroupTable, a: string, b: string): boolean {
  return a === b || kobTiedClusters(table.rows).some((tie) => tie.includes(a) && tie.includes(b));
}

/** A colocação que `teamId` precisa ter no próprio grupo para sair na posição de `proposedId`:
 *  a do mesmo nível, empatada com a dele entre os grupos e ao alcance pelo empate do grupo. */
function seatForPosition(teamId: string, proposedId: string, tables: readonly KobGroupTable[]): Seat | null {
  const target = seatOf(proposedId, tables);
  const own = seatOf(teamId, tables);
  if (!target || !own) return null;
  const seat: Seat = { table: own.table, level: target.level };
  const holder = holderOf(seat);
  if (holder === undefined || !isTiedInGroup(seat.table, teamId, holder)) return null;
  if (seat.table.groupId === target.table.groupId) return seat;
  const [row, targetRow] = [rowAt(seat), rowAt(target)];
  return row && targetRow && compareAcrossGroups(row, targetRow) === 0 ? seat : null;
}

/** O primeiro da ordem sem colocação possível na posição em que está, ou cuja colocação alguém
 *  antes dele já ocupa. `null` = existe um desempate dentro dos grupos que dá esta lista. */
export function kobMisplacedAthlete(order: readonly string[], proposed: readonly string[], tables: readonly KobGroupTable[]): string | null {
  const holders = order.map((id, i) => {
    const seat = seatForPosition(id, proposed[i] ?? '', tables);
    return seat ? holderOf(seat)! : null;
  });
  const index = holders.findIndex((holder, i) => holder === null || holders.indexOf(holder) < i);
  return index < 0 ? null : order[index]!;
}

/** A ordem só difere da proposta por trocas dentro de um empate da linha de corte. */
export function kobRespectsTies(order: readonly string[], proposed: readonly string[], ties: readonly string[][]): boolean {
  return (
    order.length === proposed.length &&
    new Set(order).size === order.length &&
    order.every((id, i) => id === proposed[i] || ties.some((tie) => tie.includes(id) && tie.includes(proposed[i]!)))
  );
}

/** O que o organizador pode confirmar, e o que um retrato pode ser sem divergir da tabela. */
export function kobIsAllowedOrder(
  order: readonly string[],
  tables: readonly KobGroupTable[],
  { qualified, cutTies }: { qualified: readonly string[]; cutTies: readonly string[][] },
): boolean {
  return kobRespectsTies(order, qualified, cutTies) && kobMisplacedAthlete(order, qualified, tables) === null;
}
