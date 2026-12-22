/**
 * Rei/Rainha da Praia: rodízio de duplas e divisão em grupos, para a prévia do
 * portal. Cópia de `functions/src/doubles-rotation.ts` e das duas funções de
 * divisão de `functions/src/king-of-beach-builder.ts`; quem grava as partidas é
 * o servidor. `kob-cases.json` roda contra os dois lados: mude nos dois.
 *
 * Funções puras; no rodízio, índices 0-based (posição do atleta no grupo).
 */

type Pair = readonly [number, number];
type Game = readonly [Pair, Pair];

export interface DoublesGame {
  /** Rodada, a partir de 1. Só o grupo de 8 tem dois jogos na mesma. */
  readonly round: number;
  readonly sideA: Pair;
  readonly sideB: Pair;
  /** Quem não joga em nenhum jogo da rodada, em ordem crescente. */
  readonly sitsOut: readonly number[];
}

export const DOUBLES_ROTATION_SIZES: readonly number[] = [4, 5, 6, 7, 8];

const range = (length: number): number[] => Array.from({ length }, (_, i) => i);

/** Cada item é uma rodada, com os jogos que podem rodar em paralelo. */
const ROUNDS_4: readonly (readonly Game[])[] = [
  [[[0, 3], [1, 2]]],
  [[[0, 1], [2, 3]]],
  [[[0, 2], [1, 3]]],
];

/** A folga gira: na rodada k+1 sai `k`, e os outros, em ordem cíclica, jogam 1º+4º × 2º+3º. */
const ROUNDS_5: readonly (readonly Game[])[] = range(5).map((k) => {
  const at = (step: number): number => (k + step) % 5;
  return [[[at(1), at(4)], [at(2), at(3)]]];
});

/** Parcial: 4 dos 5 colegas (15 pares não se dividem em jogos de duas duplas). */
const ROUNDS_6: readonly (readonly Game[])[] = [
  [[[0, 1], [2, 3]]],
  [[[1, 3], [4, 5]]],
  [[[0, 2], [1, 4]]],
  [[[2, 4], [3, 5]]],
  [[[0, 3], [1, 5]]],
  [[[0, 4], [2, 5]]],
];

/** Parcial: 4 dos 6 colegas (21 pares). */
const ROUNDS_7: readonly (readonly Game[])[] = range(7).map((i) => {
  const at = (step: number): number => (i + step) % 7;
  return [[[at(1), at(2)], [at(4), at(6)]]];
});

/** O atleta 7 é fixo e os outros giram em torno dele. */
const ROUNDS_8: readonly (readonly Game[])[] = range(7).map((r) => {
  const at = (n: number): number => (n + r) % 7;
  return [
    [[7, at(0)], [at(1), at(3)]],
    [[at(2), at(6)], [at(5), at(4)]],
  ];
});

function toGames(size: number, rounds: readonly (readonly Game[])[]): readonly DoublesGame[] {
  return rounds.flatMap((games, index) => {
    const playing = new Set(games.flat(2));
    const sitsOut = range(size).filter((athlete) => !playing.has(athlete));
    return games.map(([sideA, sideB]) => ({ round: index + 1, sideA, sideB, sitsOut }));
  });
}

const ROTATIONS: ReadonlyMap<number, readonly DoublesGame[]> = new Map([
  [4, toGames(4, ROUNDS_4)],
  [5, toGames(5, ROUNDS_5)],
  [6, toGames(6, ROUNDS_6)],
  [7, toGames(7, ROUNDS_7)],
  [8, toGames(8, ROUNDS_8)],
]);

/** Jogos do grupo, na ordem de disputa. */
export function doublesRotation(groupSize: number): readonly DoublesGame[] {
  const games = ROTATIONS.get(groupSize);
  if (!games) throw new Error(`Grupo de ${groupSize} não tem rodízio.`);
  return games;
}

/** Quantas vezes cada atleta joga (igual para todos do grupo). */
export function gamesPerAthlete(groupSize: number): number {
  const PLAYERS_PER_GAME = 4;
  return (doublesRotation(groupSize).length * PLAYERS_PER_GAME) / groupSize;
}

const MIN_GROUP = 4;
const MAX_GROUP = 8;

export interface KobGroup {
  id: string;
  teamIds: string[];
}

const isGroupSize = (n: number): boolean =>
  Number.isInteger(n) && n >= MIN_GROUP && n <= MAX_GROUP;

/**
 * Divisão mais parelha, maiores primeiro (13 em 3 → 5, 4, 4). `null` quando
 * algum grupo sairia de 4 a 8 (o servidor lança `kob_invalid_layout`).
 */
export function kobGroupSizes(athleteCount: number, groupCount: number): number[] | null {
  if (!Number.isInteger(groupCount) || groupCount < 1) return null;
  const base = Math.floor(athleteCount / groupCount);
  const larger = athleteCount % groupCount;
  const largest = larger > 0 ? base + 1 : base;
  if (!isGroupSize(base) || !isGroupSize(largest)) return null;
  return Array.from({ length: groupCount }, (_, i) => (i < larger ? largest : base));
}

/** Os índices de grupo na ordem de entrada: ida, volta, ida…, pulando os cheios. */
function serpentineOrder(sizes: readonly number[]): number[] {
  const passes = range(Math.max(0, ...sizes));
  return passes.flatMap((pass) => {
    const open = range(sizes.length).filter((group) => sizes[group] > pass);
    return pass % 2 === 0 ? open : open.reverse();
  });
}

/** Distribui a semeadura em serpentina: A, B, C, C, B, A, A… */
export function kobSerpentineGroups(
  teamIds: readonly string[],
  sizes: readonly number[],
): KobGroup[] {
  const order = serpentineOrder(sizes);
  return sizes.map((_, group) => ({
    id: String.fromCharCode('A'.charCodeAt(0) + group),
    teamIds: teamIds.filter((_id, seed) => order[seed] === group),
  }));
}
