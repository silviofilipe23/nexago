/**
 * Ranking Escada: corte da lista em grupos e rodízio de parceiros.
 * Spec: docs/superpowers/specs/2026-12-17-ranking-escada-design.md.
 *
 * Funções puras. Índices são 0-based (p1 = 0).
 */

export const BASE_GROUP_SIZE = 4;
export const LARGE_GROUP_SIZE = 5;

/** Um jogo de duplas: índices dos atletas no grupo, lado A × lado B. */
export interface RotationGame {
  readonly sideA: readonly [number, number];
  readonly sideB: readonly [number, number];
  /** Índice de quem folga (só no grupo de 5). */
  readonly sitsOut: number | null;
}

export interface GroupLayout {
  /** Tamanho de cada grupo, na ordem da lista. */
  readonly sizes: readonly number[];
  /** Quantos atletas no fim da lista ficam sem grupo na rodada (lista curta demais). */
  readonly idle: number;
}

/**
 * N = 4k + r: os r últimos grupos ficam com 5 (decisão P2). Só dá para
 * montar assim quando k ≥ r; numa lista curta demais (6, 7, 10, 11 atletas…)
 * os r últimos folgam a rodada e mantêm a posição.
 */
export function groupLayout(count: number): GroupLayout {
  if (!Number.isInteger(count) || count < BASE_GROUP_SIZE) return {sizes: [], idle: Math.max(0, count | 0)};
  const k = Math.floor(count / BASE_GROUP_SIZE);
  const r = count % BASE_GROUP_SIZE;
  if (r > k) return {sizes: Array.from({length: k}, () => BASE_GROUP_SIZE), idle: r};
  const sizes = [
    ...Array.from({length: k - r}, () => BASE_GROUP_SIZE),
    ...Array.from({length: r}, () => LARGE_GROUP_SIZE),
  ];
  return {sizes, idle: 0};
}

/** Corta a lista (já ordenada) em grupos. Os ociosos não entram. */
export function cutIntoGroups<T>(ordered: readonly T[]): {groups: T[][]; idle: T[]} {
  const {sizes, idle} = groupLayout(ordered.length);
  const groups: T[][] = [];
  let cursor = 0;
  for (const size of sizes) {
    groups.push(ordered.slice(cursor, cursor + size));
    cursor += size;
  }
  return {groups, idle: idle > 0 ? ordered.slice(ordered.length - idle) : []};
}

const ROTATION_4: readonly RotationGame[] = [
  {sideA: [0, 3], sideB: [1, 2], sitsOut: null},
  {sideA: [0, 1], sideB: [2, 3], sitsOut: null},
  {sideA: [0, 2], sideB: [1, 3], sitsOut: null},
];

/**
 * Grupo de 5: o jogo k deixa p(k) de fora; os outros quatro, em ordem cíclica
 * a partir de p(k+1), jogam (1º + 4º) × (2º + 3º). Cada par faz dupla uma vez.
 */
function rotation5(): RotationGame[] {
  const games: RotationGame[] = [];
  for (let k = 0; k < LARGE_GROUP_SIZE; k++) {
    const q = [1, 2, 3, 4].map((step) => (k + step) % LARGE_GROUP_SIZE);
    games.push({sideA: [q[0]!, q[3]!], sideB: [q[1]!, q[2]!], sitsOut: k});
  }
  return games;
}

const ROTATION_5: readonly RotationGame[] = rotation5();

export function rotationFor(groupSize: number): readonly RotationGame[] {
  if (groupSize === BASE_GROUP_SIZE) return ROTATION_4;
  if (groupSize === LARGE_GROUP_SIZE) return ROTATION_5;
  throw new Error(`Grupo de ${groupSize} não tem rodízio.`);
}

/** Responsável pelo agendamento: o último do grupo. */
export function schedulerIndex(groupSize: number): number {
  return groupSize - 1;
}

/** Deslocamento (em grupos) por colocação; negativo sobe. */
export function placeDeltas(groupSize: number): readonly number[] {
  if (groupSize === BASE_GROUP_SIZE) return [-2, -1, 1, 2];
  if (groupSize === LARGE_GROUP_SIZE) return [-2, -1, 0, 1, 2];
  throw new Error(`Grupo de ${groupSize} não tem deslocamento.`);
}

/** Deslocamento de quem levou W.O. (o mesmo de um último lugar). */
export const WALKOVER_DELTA = 2;
