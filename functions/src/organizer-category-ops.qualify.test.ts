import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {SUPPORTED_BRACKET_FORMATS, bracketMatchDoc} from "./organizer-category-ops";
import type {MatchDraft} from "./category-bracket-builders";
import type {ScoringProfile} from "./sports/scoring";

const draft = {
  round: 1,
  matchType: "knockout",
  poolId: "",
  teamAId: "a",
  teamBId: "b",
  isGroupMatch: false,
  matchNumber: 1,
} as unknown as MatchDraft;

const meta = {
  tournamentId: "t1",
  categoryId: "c1",
  bestOf: 1,
  scoringProfile: {bestOf: 1} as unknown as ScoringProfile,
};

describe("fiação do qualify na geração de chave", () => {
  it("aceita qualify_knockout como formato de chave", () => {
    assert.equal(SUPPORTED_BRACKET_FORMATS.has("qualify_knockout"), true);
  });

  it("carimba qualify: true na partida quando pedido", () => {
    assert.equal(bracketMatchDoc(draft, {...meta, qualify: true}).qualify, true);
  });

  it("não grava a chave qualify nas demais partidas", () => {
    assert.equal("qualify" in bracketMatchDoc(draft, meta), false);
  });
});
