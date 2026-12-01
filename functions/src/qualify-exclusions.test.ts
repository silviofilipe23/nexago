import {describe, it} from "node:test";
import assert from "node:assert/strict";
import type {Firestore} from "firebase-admin/firestore";
import {FakeFirestore} from "./fake-firestore.test-helper";
import {advanceBracketWinnerInternal, usesLegacyBracketAdvance} from "./organizer-match-ops";
import {tryAwardLeagueStagePointsForMatch} from "./league-ranking";
import {tryAwardGlobalRankingForMatch} from "./tournament-ranking";

const PROJECT = "test-project";
const DATA = `artifacts/${PROJECT}/public/data`;

const CATEGORY_FIELDS = {level: "Intermediário 2", minLevel: "Intermediário 1"};

/**
 * Torneio de liga com uma principal (`main`) e um qualify (`q`). Cada
 * categoria tem equipes pagas e uma Final concluída: SEM o guard do qualify,
 * essa partida pontuaria (a principal, que é o controle, de fato pontua).
 */
function seeded(): FakeFirestore {
  const fake = new FakeFirestore();
  fake.seedDoc("tournaments/t1", {
    sport: "beachVolleyball",
    leagueId: "league1",
    leagueStageId: "stage-1",
    leagueStageOrder: 1,
    rankingEnabled: true,
    categories: [
      {id: "main", name: "Principal", categoryName: "Principal", ...CATEGORY_FIELDS},
      {id: "q", name: "Qualify", categoryName: "Qualify", ...CATEGORY_FIELDS},
    ],
    qualify: {q: {mainCategoryId: "main", spots: 2, directSpots: 0}},
  });
  fake.seedDoc("leagues/league1", {});
  fake.seedDoc(`${DATA}/teams/tA`, {player1Id: "a1", player2Id: "a2"});
  fake.seedDoc(`${DATA}/teams/tB`, {player1Id: "b1", player2Id: "b2"});
  for (const categoryId of ["main", "q"]) {
    for (const teamId of ["tA", "tB"]) {
      fake.seedDoc(`${DATA}/inscriptions/i-${categoryId}-${teamId}`, {
        tournamentId: "t1",
        categoryId,
        teamId,
        isPaid: true,
      });
    }
    fake.seedDoc(`${DATA}/matches/m-${categoryId}`, matchOf(categoryId));
  }
  return fake;
}

function matchOf(categoryId: string): Record<string, unknown> {
  return {
    id: `m-${categoryId}`,
    tournamentId: "t1",
    categoryId,
    matchType: "Final",
    status: "Completed",
    winnerId: "tA",
    teamAId: "tA",
    teamBId: "tB",
    matchEndedAt: new Date("2026-11-01T12:00:00Z"),
  };
}

/** Cópia profunda do conteúdo: pega atualização em doc que já existia. */
function snapshot(fake: FakeFirestore): Record<string, unknown> {
  return structuredClone(Object.fromEntries(fake.store));
}

const asDb = (fake: FakeFirestore) => fake as unknown as Firestore;

describe("qualify fica fora do ranking", () => {
  it("controle: a principal pontua na liga com a mesma fixture", async () => {
    const fake = seeded();
    const before = snapshot(fake);
    const result = await tryAwardLeagueStagePointsForMatch(asDb(fake), PROJECT, matchOf("main"));
    assert.equal(result.awarded, true);
    assert.notDeepEqual(snapshot(fake), before);
  });

  it("controle: a principal pontua no ranking global com a mesma fixture", async () => {
    const fake = seeded();
    const before = snapshot(fake);
    const result = await tryAwardGlobalRankingForMatch(asDb(fake), PROJECT, matchOf("main"));
    assert.equal(result.awarded, true);
    assert.notDeepEqual(snapshot(fake), before);
  });

  it("ranking da liga não pontua partida de qualify", async () => {
    const fake = seeded();
    const before = snapshot(fake);
    const result = await tryAwardLeagueStagePointsForMatch(asDb(fake), PROJECT, matchOf("q"));
    assert.deepEqual(result, {awarded: false, teamsUpdated: 0});
    assert.deepEqual(snapshot(fake), before);
  });

  it("ranking global não pontua partida de qualify", async () => {
    const fake = seeded();
    const before = snapshot(fake);
    const result = await tryAwardGlobalRankingForMatch(asDb(fake), PROJECT, matchOf("q"));
    assert.deepEqual(result, {awarded: false, teamsUpdated: 0});
    assert.deepEqual(snapshot(fake), before);
  });
});

describe("qualify fora do avanço legado", () => {
  it("usesLegacyBracketAdvance é falso para partida de qualify", () => {
    assert.equal(
      usesLegacyBracketAdvance({qualify: true, round: 2, matchNumber: 9}),
      false,
    );
    assert.equal(usesLegacyBracketAdvance({round: 1, matchNumber: 3}), true);
  });

  function advanceFixture(qualify: boolean): {fake: FakeFirestore; match: Record<string, unknown>} {
    const fake = new FakeFirestore();
    const match = {
      id: "r1m1",
      tournamentId: "t1",
      categoryId: "q",
      matchType: "knockout",
      round: 1,
      matchNumber: 1,
      winnerId: "tA",
      teamAId: "tA",
      teamBId: "tB",
      ...(qualify ? {qualify: true} : {}),
    };
    fake.seedDoc(`${DATA}/matches/r1m1`, match);
    fake.seedDoc(`${DATA}/matches/r2m1`, {
      id: "r2m1",
      tournamentId: "t1",
      categoryId: "q",
      matchType: "knockout",
      round: 2,
      matchNumber: 1,
      teamAId: null,
      teamBId: null,
    });
    return {fake, match};
  }

  it("controle: sem qualify o vencedor preenche a rodada seguinte", async () => {
    const {fake, match} = advanceFixture(false);
    const result = await advanceBracketWinnerInternal(asDb(fake), PROJECT, match);
    assert.equal(result.advanced, true);
    assert.equal(fake.store.get(`${DATA}/matches/r2m1`)!.teamAId, "tA");
  });

  it("partida de qualify não preenche a rodada seguinte pelo legado", async () => {
    const {fake, match} = advanceFixture(true);
    const before = snapshot(fake);
    const result = await advanceBracketWinnerInternal(asDb(fake), PROJECT, match);
    assert.equal(result.advanced, false);
    assert.deepEqual(snapshot(fake), before);
  });
});
