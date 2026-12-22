import {describe, it} from "node:test";
import assert from "node:assert/strict";
import type {Firestore} from "firebase-admin/firestore";
import {FakeFirestore} from "./fake-firestore.test-helper";
import {
  loadTournamentVotingFlag,
  parseTournamentVotingFlag,
  TOURNAMENT_VOTING_CONFIG_PATH,
} from "./tournament-voting-config";

describe("parseTournamentVotingFlag", () => {
  it("desligado quando o doc falta ou o valor não é exatamente true", () => {
    for (const raw of [undefined, null, {}, {enabled: "true"}, {enabled: 1}, {enabled: false}]) {
      assert.equal(parseTournamentVotingFlag(raw), false);
    }
  });

  it("ligado só com enabled: true", () => {
    assert.equal(parseTournamentVotingFlag({enabled: true}), true);
  });
});

describe("loadTournamentVotingFlag", () => {
  it("lê appConfig/tournamentVoting", async () => {
    const fake = new FakeFirestore();
    assert.equal(TOURNAMENT_VOTING_CONFIG_PATH, "appConfig/tournamentVoting");
    assert.equal(await loadTournamentVotingFlag(fake as unknown as Firestore), false);
    fake.seedDoc(TOURNAMENT_VOTING_CONFIG_PATH, {enabled: true});
    assert.equal(await loadTournamentVotingFlag(fake as unknown as Firestore), true);
  });
});
