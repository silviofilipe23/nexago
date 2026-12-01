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
  });

  it("9 times, 4 vagas: folga carrega teamId e numeração é única", () => {
    const r = buildQualifyKnockoutMatches(ids(9), 4);
    assert.equal(r.matches.length, 5);
    assert.equal(r.matches.filter((m) => m.round === 1).length, 1);
    const r2 = r.matches.filter((m) => m.round === 2);
    assert.equal(r2.length, 4);
    const first = r.matches.find((m) => m.round === 1)!;
    for (const m of r2) {
      for (const [id, desc] of [
        [m.teamAId, m.teamADescription],
        [m.teamBId, m.teamBDescription],
      ] as const) {
        assert.ok(id !== "" || /^Vencedor Jogo #\d+$/.test(desc ?? ""));
        if (id === "") assert.equal(desc, `Vencedor Jogo #${first.matchNumber}`);
      }
    }
    assert.equal(new Set(r.matches.map((m) => m.matchNumber)).size, 5);
    assert.deepEqual(r.matches.map((m) => m.matchNumber).sort((a, b) => a - b), [1, 2, 3, 4, 5]);
    assertNoFinalOrThird(r.matches);
  });

  it("lança RangeError quando times <= vagas", () => {
    assert.throws(() => buildQualifyKnockoutMatches(ids(4), 4), RangeError);
    assert.throws(() => buildQualifyKnockoutMatches(ids(2), 4), RangeError);
  });
});
