import {describe, it} from "node:test";
import assert from "node:assert/strict";
import type {Firestore} from "firebase-admin/firestore";
import {FakeFirestore} from "./fake-firestore.test-helper";
import {usesLegacyBracketAdvance} from "./organizer-match-ops";
import {tryAwardLeagueStagePointsForMatch} from "./league-ranking";
import {tryAwardGlobalRankingForMatch} from "./tournament-ranking";

const PROJECT = "test-project";

const TOURNAMENT = {
  leagueId: "league1",
  rankingEnabled: true,
  categories: [{id: "main", name: "Principal"}, {id: "q", name: "Qualify"}],
  qualify: {q: {mainCategoryId: "main", spots: 2, directSpots: 0}},
};

const QUALIFY_MATCH = {
  id: "m1",
  tournamentId: "t1",
  categoryId: "q",
  matchType: "knockout",
  qualify: true,
  round: 2,
  matchNumber: 1,
  status: "Completed",
  winnerId: "teamA",
  teamAId: "teamA",
  teamBId: "teamB",
};

function seeded(): {fake: FakeFirestore; before: string[]} {
  const fake = new FakeFirestore();
  fake.seedDoc("tournaments/t1", TOURNAMENT);
  fake.seedDoc("leagues/league1", {});
  return {fake, before: [...fake.store.keys()].sort()};
}

describe("qualify fica fora do avanço legado e do ranking", () => {
  it("usesLegacyBracketAdvance é falso para partida de qualify", () => {
    assert.equal(
      usesLegacyBracketAdvance({qualify: true, round: 2, matchNumber: 9}),
      false,
    );
    assert.equal(usesLegacyBracketAdvance({round: 1, matchNumber: 3}), true);
  });

  it("ranking da liga não pontua partida de qualify", async () => {
    const {fake, before} = seeded();
    const result = await tryAwardLeagueStagePointsForMatch(
      fake as unknown as Firestore,
      PROJECT,
      QUALIFY_MATCH,
    );
    assert.deepEqual(result, {awarded: false, teamsUpdated: 0});
    assert.deepEqual([...fake.store.keys()].sort(), before);
  });

  it("ranking global não pontua partida de qualify", async () => {
    const {fake, before} = seeded();
    const result = await tryAwardGlobalRankingForMatch(
      fake as unknown as Firestore,
      PROJECT,
      QUALIFY_MATCH,
    );
    assert.deepEqual(result, {awarded: false, teamsUpdated: 0});
    assert.deepEqual([...fake.store.keys()].sort(), before);
  });
});
