import {isMatchCompleted} from "./match-status";

/**
 * Tabela individual do Rei/Rainha da Praia. Sempre derivada das partidas, nunca
 * acumulada: corrigir um placar muda a tabela sozinho e reprocessar não duplica
 * ponto. Módulo puro.
 */

export interface KobGame {
  readonly sideA: readonly string[];
  readonly sideB: readonly string[];
  readonly winner: "A" | "B" | null;
  readonly pointsA: number;
  readonly pointsB: number;
}

export interface KobRow {
  teamId: string;
  played: number;
  wins: number;
  losses: number;
  points: number;
  scored: number;
  conceded: number;
  balance: number;
}

export interface KobGroupTable {
  groupId: string;
  order: string[];
  rows: KobRow[];
}

export interface KobDivergence {
  added: string[];
  removed: string[];
  reordered: boolean;
}

function idList(raw: unknown): string[] {
  if (!Array.isArray(raw)) return [];
  return raw.map((id) => String(id ?? "").trim()).filter((id) => id.length > 0);
}

function sumSets(sets: unknown, side: "a" | "b"): number {
  if (!Array.isArray(sets)) return 0;
  return sets.reduce<number>((sum, set) => {
    const value = Number((set as Record<string, unknown> | null)?.[side]);
    return Number.isFinite(value) ? sum + Math.max(0, value) : sum;
  }, 0);
}

function winnerSide(data: Record<string, unknown>): KobGame["winner"] {
  const winnerId = String(data.winnerId ?? "").trim();
  if (!winnerId) return null;
  if (winnerId === String(data.teamAId ?? "").trim()) return "A";
  if (winnerId === String(data.teamBId ?? "").trim()) return "B";
  return null;
}

/** Jogo concluído de Rei/Rainha; `null` se não terminou ou ainda é vaga sem elenco. */
export function kobGameFromMatch(data: Record<string, unknown>): KobGame | null {
  if (!isMatchCompleted(data.status)) return null;
  const sideA = idList(data.kobSideA);
  const sideB = idList(data.kobSideB);
  if (sideA.length === 0 || sideB.length === 0) return null;
  return {
    sideA,
    sideB,
    winner: winnerSide(data),
    // W.O. apaga `sets`: vale vitória/derrota sem pontos de jogo.
    pointsA: sumSets(data.sets, "a"),
    pointsB: sumSets(data.sets, "b"),
  };
}

function emptyRow(teamId: string): KobRow {
  return {teamId, played: 0, wins: 0, losses: 0, points: 0, scored: 0, conceded: 0, balance: 0};
}

function addGame(row: KobRow, game: KobGame, pointsPerWin: number): KobRow {
  const onA = game.sideA.includes(row.teamId);
  if (!onA && !game.sideB.includes(row.teamId)) return row;
  const won = game.winner === (onA ? "A" : "B");
  const lost = game.winner !== null && !won;
  const scored = row.scored + (onA ? game.pointsA : game.pointsB);
  const conceded = row.conceded + (onA ? game.pointsB : game.pointsA);
  return {
    teamId: row.teamId,
    played: row.played + 1,
    wins: row.wins + (won ? 1 : 0),
    losses: row.losses + (lost ? 1 : 0),
    points: row.points + (won ? pointsPerWin : 0),
    scored,
    conceded,
    balance: scored - conceded,
  };
}

/** Uma linha por atleta, na ordem de `athleteIds`. */
export function tallyKobGroup(
  athleteIds: readonly string[],
  games: readonly KobGame[],
  pointsPerWin: number,
): KobRow[] {
  return athleteIds.map((id) =>
    games.reduce((row, game) => addGame(row, game, pointsPerWin), emptyRow(id)),
  );
}

/** Ordem dentro do grupo, antes da semeadura; 0 = empate em tudo. */
function compareInGroup(a: KobRow, b: KobRow): number {
  return (
    b.points - a.points ||
    b.wins - a.wins ||
    b.balance - a.balance ||
    b.scored - a.scored ||
    a.conceded - b.conceded
  );
}

function perGame(total: number, played: number): number {
  return played === 0 ? 0 : total / played;
}

/**
 * Ordem entre grupos, sempre por jogo: quem está em grupo maior joga mais.
 * Pontos por jogo ordenam igual ao aproveitamento, porque a vitória vale o
 * mesmo em toda a categoria.
 */
export function compareAcrossGroups(a: KobRow, b: KobRow): number {
  return (
    perGame(b.points, b.played) - perGame(a.points, a.played) ||
    perGame(b.balance, b.played) - perGame(a.balance, a.played) ||
    perGame(b.scored, b.played) - perGame(a.scored, a.played) ||
    perGame(a.conceded, a.played) - perGame(b.conceded, b.played)
  );
}

export function rankKobGroup(rows: readonly KobRow[], seedOrder: readonly string[]): string[] {
  const seedOf = (id: string): number => {
    const index = seedOrder.indexOf(id);
    return index < 0 ? seedOrder.length : index;
  };
  return [...rows]
    .sort((a, b) => compareInGroup(a, b) || seedOf(a.teamId) - seedOf(b.teamId))
    .map((row) => row.teamId);
}

/** Grupos de 2+ itens ligados por `tied`, direta ou indiretamente, na ordem de entrada. */
function tiedComponents<T>(items: readonly T[], tied: (a: T, b: T) => boolean): T[][] {
  const components = items.reduce<T[][]>((current, item) => {
    const isLinked = (component: T[]): boolean => component.some((member) => tied(member, item));
    const merged = [...current.filter(isLinked).flat(), item];
    return [...current.filter((component) => !isLinked(component)), merged];
  }, []);
  return components
    .filter((component) => component.length > 1)
    .map((component) => items.filter((item) => component.includes(item)));
}

/** Empatados em todos os critérios: só a semeadura os separa. */
export function kobTiedClusters(rows: readonly KobRow[]): string[][] {
  return tiedComponents(rows, (a, b) => compareInGroup(a, b) === 0)
    .map((cluster) => cluster.map((row) => row.teamId));
}

interface Contender {
  readonly groupId: string;
  /** Colocação no grupo, a partir de 0. */
  readonly level: number;
  readonly row: KobRow;
}

function contendersOf(group: KobGroupTable): Contender[] {
  return group.order.map((teamId, level) => ({
    groupId: group.groupId,
    level,
    row: group.rows.find((row) => row.teamId === teamId) ?? emptyRow(teamId),
  }));
}

function compareGroupId(a: string, b: string): number {
  if (a === b) return 0;
  return a < b ? -1 : 1;
}

function areContendersTied(a: Contender, b: Contender): boolean {
  if (a.groupId === b.groupId) return compareInGroup(a.row, b.row) === 0;
  return a.level === b.level && compareAcrossGroups(a.row, b.row) === 0;
}

/**
 * Corte da classificatória: todos os 1ºs, depois todos os 2ºs…; dentro do mesmo
 * nível, a comparação entre grupos.
 *
 * `cutTies` traz só os empates que atravessam a linha de corte. Empate dentro do
 * grupo e empate entre grupos se encadeiam: se A1 e A2 só se separam pela
 * semeadura e A2 empata com B2, a vaga está em aberto entre os três.
 */
export function kobQualifiers(
  groups: readonly KobGroupTable[],
  count: number,
): {qualified: string[]; cutTies: string[][]} {
  const ranking = groups
    .flatMap(contendersOf)
    .sort(
      (a, b) =>
        a.level - b.level ||
        compareAcrossGroups(a.row, b.row) ||
        compareGroupId(a.groupId, b.groupId),
    );
  const qualified = ranking.slice(0, Math.max(0, count)).map(({row}) => row.teamId);
  const isIn = (id: string): boolean => qualified.includes(id);
  const cutTies = tiedComponents(ranking, areContendersTied)
    .map((component) => component.map(({row}) => row.teamId))
    .filter((ids) => ids.some(isIn) && !ids.every(isIn));
  return {qualified, cutTies};
}

/** Diferença entre o retrato gravado e a tabela atual; `null` = igual. */
export function kobDivergence(
  snapshot: readonly string[],
  current: readonly string[],
): KobDivergence | null {
  const added = current.filter((id) => !snapshot.includes(id));
  const removed = snapshot.filter((id) => !current.includes(id));
  const keptBefore = snapshot.filter((id) => current.includes(id));
  const keptNow = current.filter((id) => snapshot.includes(id));
  const reordered = keptBefore.some((id, index) => id !== keptNow[index]);
  if (added.length === 0 && removed.length === 0 && !reordered) return null;
  return {added, removed, reordered};
}
