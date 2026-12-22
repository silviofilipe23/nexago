import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {DOUBLES_ROTATION_SIZES, doublesRotation, gamesPerAthlete} from "./doubles-rotation";
import type {DoublesGame} from "./doubles-rotation";
import {rotationFor} from "./ladder/ladder-groups";

const GAMES_BY_SIZE: Readonly<Record<number, number>> = {4: 3, 5: 5, 6: 6, 7: 7, 8: 14};
const GAMES_PER_ATHLETE: Readonly<Record<number, number>> = {4: 3, 5: 4, 6: 4, 7: 4, 8: 7};

const playersOf = (game: DoublesGame): number[] => [...game.sideA, ...game.sideB];
const athletesOf = (size: number): number[] => Array.from({length: size}, (_, i) => i);
const pairKey = (pair: readonly [number, number]): string => [...pair].sort((a, b) => a - b).join("-");

function gamesByRound(size: number): Map<number, DoublesGame[]> {
  const rounds = new Map<number, DoublesGame[]>();
  for (const game of doublesRotation(size)) {
    rounds.set(game.round, [...(rounds.get(game.round) ?? []), game]);
  }
  return rounds;
}

describe("doublesRotation", () => {
  it("cobre os grupos de 4 a 8", () => {
    assert.deepEqual([...DOUBLES_ROTATION_SIZES], [4, 5, 6, 7, 8]);
  });

  for (const size of [4, 5, 6, 7, 8]) {
    describe(`grupo de ${size}`, () => {
      it("tem o número certo de jogos, com rodadas numeradas de 1 em diante", () => {
        assert.equal(doublesRotation(size).length, GAMES_BY_SIZE[size]);
        const rounds = [...gamesByRound(size).keys()];
        assert.deepEqual(rounds, rounds.map((_, i) => i + 1));
      });

      it("todos jogam o mesmo número de jogos", () => {
        assert.equal(gamesPerAthlete(size), GAMES_PER_ATHLETE[size]);
        const played = doublesRotation(size).flatMap(playersOf);
        for (const athlete of athletesOf(size)) {
          assert.equal(played.filter((p) => p === athlete).length, GAMES_PER_ATHLETE[size]);
        }
        assert.equal(played.every((p) => athletesOf(size).includes(p)), true);
      });

      it("ninguém repete parceiro", () => {
        const pairs = doublesRotation(size).flatMap((g) => [pairKey(g.sideA), pairKey(g.sideB)]);
        assert.equal(new Set(pairs).size, pairs.length);
      });

      it("ninguém aparece duas vezes na rodada e folga quem não joga nela", () => {
        for (const games of gamesByRound(size).values()) {
          const playing = games.flatMap(playersOf);
          assert.equal(new Set(playing).size, playing.length);
          const resting = athletesOf(size).filter((a) => !playing.includes(a));
          for (const game of games) assert.deepEqual([...game.sitsOut], resting);
        }
      });
    });
  }

  for (const size of [4, 5, 8]) {
    it(`grupo de ${size}: todo par faz dupla exatamente uma vez`, () => {
      const pairs = doublesRotation(size).flatMap((g) => [pairKey(g.sideA), pairKey(g.sideB)]);
      assert.equal(new Set(pairs).size, (size * (size - 1)) / 2);
    });
  }

  for (const size of [5, 6, 7]) {
    it(`grupo de ${size}: ninguém folga duas rodadas seguidas`, () => {
      const games = doublesRotation(size);
      games.slice(1).forEach((game, i) => {
        assert.deepEqual(game.sitsOut.filter((a) => games[i]!.sitsOut.includes(a)), []);
      });
    });
  }

  it("grupo de 8: duas partidas por rodada", () => {
    const rounds = gamesByRound(8);
    assert.equal(rounds.size, 7);
    for (const games of rounds.values()) assert.equal(games.length, 2);
  });

  it("fora de 4 a 8 não há rodízio", () => {
    for (const size of [0, 3, 9, 4.5]) {
      assert.throws(() => doublesRotation(size), /rodízio/);
      assert.throws(() => gamesPerAthlete(size), /rodízio/);
    }
  });
});

/** Valores copiados do Ranking Escada antes de ele passar a derivar daqui. */
describe("Ranking Escada continua com o mesmo rodízio", () => {
  it("grupo de 4", () => {
    assert.deepEqual(rotationFor(4), [
      {sideA: [0, 3], sideB: [1, 2], sitsOut: null},
      {sideA: [0, 1], sideB: [2, 3], sitsOut: null},
      {sideA: [0, 2], sideB: [1, 3], sitsOut: null},
    ]);
  });

  it("grupo de 5", () => {
    assert.deepEqual(rotationFor(5), [
      {sideA: [1, 4], sideB: [2, 3], sitsOut: 0},
      {sideA: [2, 0], sideB: [3, 4], sitsOut: 1},
      {sideA: [3, 1], sideB: [4, 0], sitsOut: 2},
      {sideA: [4, 2], sideB: [0, 1], sitsOut: 3},
      {sideA: [0, 3], sideB: [1, 2], sitsOut: 4},
    ]);
  });

  it("continua recusando os outros tamanhos", () => {
    assert.throws(() => rotationFor(6), /Grupo de 6 não tem rodízio/);
  });
});
