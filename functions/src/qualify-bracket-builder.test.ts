import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {
  buildQualifyKnockoutMatches,
  qualifyBracketShape,
} from "./qualify-bracket-builder";
import type {MatchDraft} from "./category-bracket-builders";

const ids = (n: number) => Array.from({length: n}, (_, i) => `t${i + 1}`);

function normalizedType(m: MatchDraft): string {
  return m.matchType.trim().toLowerCase();
}

function assertNoFinalOrThird(matches: MatchDraft[]): void {
  for (const m of matches) {
    assert.notEqual(normalizedType(m), "final");
    assert.notEqual(normalizedType(m), "third place");
    assert.equal(m.matchType, "knockout");
    assert.equal(m.poolId, "");
    assert.equal(m.isGroupMatch, false);
  }
}

describe("qualifyBracketShape", () => {
  it("calcula rodadas pelo menor k com spots * 2^k >= times", () => {
    assert.deepEqual(qualifyBracketShape(8, 4), {sections: 4, rounds: 1, sectionSize: 2});
    assert.equal(qualifyBracketShape(16, 4).rounds, 2);
    assert.equal(qualifyBracketShape(9, 4).rounds, 2);
    assert.equal(qualifyBracketShape(6, 3).rounds, 1);
  });
});

describe("buildQualifyKnockoutMatches", () => {
  it("8 times, 4 vagas: 4 partidas de rodada 1 sem avanço", () => {
    const r = buildQualifyKnockoutMatches(ids(8), 4);
    assert.equal(r.matches.length, 4);
    assert.ok(r.matches.every((m) => m.round === 1 && !m.winnerAdvance));
    assert.deepEqual(r.directQualifiers, []);
    assertNoFinalOrThird(r.matches);
  });

  it("5 times, 4 vagas: 1 partida e seeds 1, 2 e 3 direto", () => {
    const r = buildQualifyKnockoutMatches(ids(5), 4);
    assert.equal(r.matches.length, 1);
    assert.deepEqual(r.directQualifiers, ["t1", "t2", "t3"]);
    assertNoFinalOrThird(r.matches);
  });

  it("16 times, 4 vagas: 12 partidas e seeds 1-4 em seções distintas", () => {
    const r = buildQualifyKnockoutMatches(ids(16), 4);
    assert.equal(r.matches.length, 12);
    const r1 = r.matches.filter((m) => m.round === 1);
    assert.equal(r1.length, 8);
    assert.equal(r.matches.filter((m) => m.round === 2).length, 4);
    assert.ok(r1.every((m) => m.winnerAdvance?.round === 2));
    assertNoFinalOrThird(r.matches);

    const byNumber = new Map(r.matches.map((m) => [m.matchNumber, m]));
    const finalOf = (teamId: string): number => {
      let m = r.matches.find((x) => x.teamAId === teamId || x.teamBId === teamId)!;
      while (m.winnerAdvance) m = byNumber.get(m.winnerAdvance.matchNumber)!;
      return m.matchNumber;
    };
    const finals = ["t1", "t2", "t3", "t4"].map(finalOf);
    assert.equal(new Set(finals).size, 4);

    for (const target of r.matches.filter((m) => m.round === 2)) {
      const feeders = r1.filter((m) => m.winnerAdvance?.matchNumber === target.matchNumber);
      assert.equal(feeders.length, 2);
      const slots = feeders.map((m) => m.winnerAdvance!.teamSlot).sort();
      assert.deepEqual(slots, ["teamAId", "teamBId"]);
      for (const f of feeders) {
        const desc = f.winnerAdvance!.teamSlot === "teamAId" ?
          target.teamADescription : target.teamBDescription;
        assert.equal(desc, `Vencedor Jogo #${f.matchNumber}`);
      }
    }
  });

  it("9 times, 4 vagas: folga carrega o time certo e o avanço aponta o lado certo", () => {
    const r = buildQualifyKnockoutMatches(ids(9), 4);
    assert.equal(r.matches.length, 5);
    const r1 = r.matches.filter((m) => m.round === 1);
    assert.equal(r1.length, 1);
    const first = r1[0]!;
    assert.equal(first.matchNumber, 1);
    assert.deepEqual([first.teamAId, first.teamBId], ["t8", "t9"]);
    assert.deepEqual(first.winnerAdvance, {matchNumber: 2, teamSlot: "teamBId", round: 2});

    const r2 = r.matches.filter((m) => m.round === 2);
    assert.equal(r2.length, 4);
    assert.deepEqual(r2.map((m) => m.matchNumber), [2, 3, 4, 5]);
    const sides = r2.map((m) => [m.teamAId, m.teamBId]);
    assert.deepEqual(sides, [["t1", ""], ["t2", "t7"], ["t3", "t6"], ["t4", "t5"]]);
    assert.equal(r2[0]!.teamBDescription, "Vencedor Jogo #1");
    assert.equal(r2[0]!.teamADescription, undefined);
    assert.ok(r2.slice(1).every((m) => !m.teamADescription && !m.teamBDescription));
    assert.ok(r2.every((m) => !m.winnerAdvance));
    assert.equal(new Set(r.matches.map((m) => m.matchNumber)).size, 5);
    assertNoFinalOrThird(r.matches);
  });

  it("lança RangeError quando times <= vagas", () => {
    assert.throws(() => buildQualifyKnockoutMatches(ids(4), 4), RangeError);
    assert.throws(() => buildQualifyKnockoutMatches(ids(2), 4), RangeError);
  });
});
