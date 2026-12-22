import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {
  AUTO_ANNOUNCE_MS,
  awardLabel,
  checkVoteTarget,
  nextPhase,
  percentages,
  pickWinners,
  placementFromMatches,
  publicLeaders,
  resolvePhoneLock,
  tallyBallots,
  voteWeight,
  voterGate,
  sameFields,
  recountKey,
  votingClosedMessage,
  type BallotLike,
  type Candidate,
  type TallyRow,
} from "./tournament-voting-logic";

const cand = (uid: string, teamId: string): Candidate => ({
  uid, teamId, name: `N-${uid}`, photoUrl: null, teamLabel: `T-${teamId}`,
});
const candidates = [cand("a1", "A"), cand("a2", "A"), cand("b1", "B"), cand("c1", "C")];
const ballot = (voterUid: string, candidateUid: string, weight: 1 | 3, pendingPhone = false): BallotLike =>
  ({voterUid, candidateUid, weight, pendingPhone});
const row = (uid: string, points: number, athleteVotes: number, placement: number): TallyRow =>
  ({uid, name: uid, teamLabel: "", placement, points, athleteVotes, publicVotes: 0, pct: 0});

describe("voteWeight", () => {
  it("weights candidates 3 and outsiders 1", () => {
    assert.equal(voteWeight("a1", candidates), 3);
    assert.equal(voteWeight("zzz", candidates), 1);
  });
});

describe("checkVoteTarget", () => {
  it("rejects self, teammate and non-candidate; accepts others", () => {
    assert.deepEqual(checkVoteTarget("a1", "a1", candidates), {ok: false, reason: "self_vote"});
    assert.deepEqual(checkVoteTarget("a1", "a2", candidates), {ok: false, reason: "teammate_vote"});
    assert.deepEqual(checkVoteTarget("x", "nobody", candidates), {ok: false, reason: "not_candidate"});
    assert.deepEqual(checkVoteTarget("a1", "b1", candidates), {ok: true});
    assert.deepEqual(checkVoteTarget("x", "b1", candidates), {ok: true});
  });
});

describe("voterGate", () => {
  it("lets old accounts vote and demands SMS from new ones", () => {
    assert.equal(voterGate({accountCreatedMs: 999, firstOpenedAtMs: 1000, phoneVerified: false}), "ok");
    assert.equal(voterGate({accountCreatedMs: 1001, firstOpenedAtMs: 1000, phoneVerified: false}), "needs_phone");
    assert.equal(voterGate({accountCreatedMs: 1001, firstOpenedAtMs: 1000, phoneVerified: true}), "ok");
    assert.equal(voterGate({accountCreatedMs: 1001, firstOpenedAtMs: null, phoneVerified: false}), "ok");
    assert.equal(voterGate({accountCreatedMs: null, firstOpenedAtMs: 1000, phoneVerified: false}), "needs_phone");
    assert.equal(voterGate({accountCreatedMs: null, firstOpenedAtMs: 1000, phoneVerified: true}), "ok");
  });
});

describe("resolvePhoneLock", () => {
  it("resolves the lock cases", () => {
    assert.equal(resolvePhoneLock(null, {voterUid: "u", verified: false}), "free");
    assert.equal(resolvePhoneLock({voterUid: "u", verified: false}, {voterUid: "u", verified: true}), "same");
    assert.equal(resolvePhoneLock({voterUid: "o", verified: false}, {voterUid: "u", verified: true}), "takeover");
    assert.equal(resolvePhoneLock({voterUid: "o", verified: true}, {voterUid: "u", verified: true}), "reject");
    assert.equal(resolvePhoneLock({voterUid: "o", verified: false}, {voterUid: "u", verified: false}), "reject");
    assert.equal(resolvePhoneLock({voterUid: "o", verified: true}, {voterUid: "u", verified: false}), "reject");
  });
});

describe("tallyBallots", () => {
  const placement = new Map([["a1", 1], ["a2", 1], ["b1", 2]]);
  it("ignores pending and non-candidate ballots, sums weights, sorts", () => {
    const rows = tallyBallots([
      ballot("v1", "b1", 1),
      ballot("v2", "b1", 1),
      ballot("v3", "b1", 1),
      ballot("v4", "a1", 3),
      ballot("v5", "c1", 1, true),
      ballot("v6", "ghost", 3),
    ], candidates, placement);
    assert.deepEqual(rows.map((r) => [r.uid, r.points, r.athleteVotes, r.publicVotes]), [
      ["a1", 3, 1, 0], ["b1", 3, 0, 3], ["a2", 0, 0, 0], ["c1", 0, 0, 0],
    ]);
    assert.equal(rows.find((r) => r.uid === "c1")?.placement, 5);
    assert.equal(rows.reduce((s, r) => s + r.pct, 0), 100);
  });
  it("breaks ties by placement ascending last", () => {
    const rows = tallyBallots([ballot("v1", "a1", 1), ballot("v2", "b1", 1)], candidates, placement);
    assert.deepEqual(rows.slice(0, 2).map((r) => r.uid), ["a1", "b1"]);
  });
  it("gives zero pct when there are no votes", () => {
    assert.ok(tallyBallots([], candidates, placement).every((r) => r.pct === 0));
  });
});

describe("percentages", () => {
  it("uses largest remainder and sums to 100", () => {
    const result = percentages([52, 41, 22, 16, 12]);
    assert.deepEqual(result, [36, 29, 15, 11, 9]);
    assert.equal(result.reduce((s, n) => s + n, 0), 100);
  });
  it("handles empty and all-zero", () => {
    assert.deepEqual(percentages([]), []);
    assert.deepEqual(percentages([0, 0, 0]), [0, 0, 0]);
  });
});

describe("pickWinners", () => {
  it("single leader", () => {
    assert.deepEqual(pickWinners([row("a", 5, 0, 3), row("b", 3, 0, 1)]), {winnerUids: ["a"], sharedPrize: false});
  });
  it("tie on points broken by athlete votes, then placement", () => {
    assert.deepEqual(pickWinners([row("a", 4, 1, 3), row("b", 4, 0, 1)]), {winnerUids: ["a"], sharedPrize: false});
    assert.deepEqual(pickWinners([row("a", 4, 1, 3), row("b", 4, 1, 1)]), {winnerUids: ["b"], sharedPrize: false});
  });
  it("full tie shares the prize", () => {
    assert.deepEqual(pickWinners([row("a", 4, 1, 2), row("b", 4, 1, 2), row("c", 1, 0, 1)]),
      {winnerUids: ["a", "b"], sharedPrize: true});
  });
  it("no votes means no winner", () => {
    assert.deepEqual(pickWinners([row("a", 0, 0, 1)]), {winnerUids: [], sharedPrize: false});
    assert.deepEqual(pickWinners([]), {winnerUids: [], sharedPrize: false});
  });
});

describe("publicLeaders", () => {
  it("returns top 3 plus aggregated others", () => {
    const rows = ["a", "b", "c", "d", "e"].map((u, i) => ({...row(u, 5 - i, 0, 5), pct: [40, 30, 20, 6, 4][i]}));
    const result = publicLeaders(rows);
    assert.deepEqual(result.leaders.map((r) => r.uid), ["a", "b", "c"]);
    assert.equal(result.othersCount, 2);
    assert.equal(result.othersPct, 10);
  });
  it("has no others when 3 or fewer", () => {
    assert.deepEqual(publicLeaders([row("a", 1, 0, 1)]).othersCount, 0);
  });
  it("leaves 0-point candidates out of leaders and others", () => {
    const rows = [
      {...row("a", 3, 1, 1), pct: 75},
      {...row("b", 1, 0, 2), pct: 25},
      row("c", 0, 0, 3),
      row("d", 0, 0, 4),
      row("e", 0, 0, 5),
    ];
    const result = publicLeaders(rows);
    assert.deepEqual(result.leaders.map((r) => r.uid), ["a", "b"]);
    assert.equal(result.othersCount, 0);
    assert.equal(result.othersPct, 0);
  });
  it("counts only voted candidates in others", () => {
    const pcts = [40, 30, 20, 10, 0, 0];
    const rows = ["a", "b", "c", "d", "e", "f"].map((u, i) =>
      ({...row(u, [4, 3, 2, 1, 0, 0][i], 0, 5), pct: pcts[i]}));
    const result = publicLeaders(rows);
    assert.deepEqual(result.leaders.map((r) => r.uid), ["a", "b", "c"]);
    assert.equal(result.othersCount, 1);
    assert.equal(result.othersPct, 10);
  });
  it("is empty when nobody voted", () => {
    const result = publicLeaders([row("a", 0, 0, 1), row("b", 0, 0, 2)]);
    assert.deepEqual(result, {leaders: [], othersCount: 0, othersPct: 0});
  });
});

describe("nextPhase", () => {
  const base = {
    phase: "waiting" as const, bracketPublished: false, finalHasBothTeams: false,
    finalCompleted: false, nowMs: 1000, overAtMs: 5000, closedAtMs: null as number | null,
  };
  it("waiting opens when bracket is published", () => {
    assert.equal(nextPhase({...base, bracketPublished: true}), "open");
    assert.equal(nextPhase(base), "waiting");
  });
  it("open goes to final_stretch, then closed", () => {
    const open = {...base, phase: "open" as const, bracketPublished: true};
    assert.equal(nextPhase({...open, finalHasBothTeams: true}), "final_stretch");
    assert.equal(nextPhase({...open, finalCompleted: true}), "closed");
    assert.equal(nextPhase({...open, nowMs: 5000}), "closed");
    assert.equal(nextPhase({...open, phase: "final_stretch", finalCompleted: true}), "closed");
    assert.equal(nextPhase({...open, phase: "final_stretch", nowMs: 6000}), "closed");
    assert.equal(nextPhase(open), "open");
  });
  it("closed announces after the delay; terminal phases never go back", () => {
    const closed = {...base, phase: "closed" as const, bracketPublished: true, closedAtMs: 1000};
    assert.equal(nextPhase({...closed, nowMs: 1000 + AUTO_ANNOUNCE_MS - 1}), "closed");
    assert.equal(nextPhase({...closed, nowMs: 1000 + AUTO_ANNOUNCE_MS}), "announced");
    assert.equal(nextPhase({...closed, phase: "announced", nowMs: 1}), "announced");
    assert.equal(nextPhase({...closed, phase: "cancelled", finalHasBothTeams: true}), "cancelled");
  });
});

describe("awardLabel", () => {
  it("applies gender or custom name", () => {
    assert.equal(awardLabel("Melhor jogador da competição", "F", null), "Melhor jogadora da competição");
    assert.equal(awardLabel("Melhor jogador da competição", "M", null), "Melhor jogador da competição");
    assert.equal(awardLabel("Melhor jogador da competição", null, "Melhor atleta da competição"), "Melhor atleta da competição");
    assert.equal(awardLabel("Melhor jogador da competição", null, null), "Melhor jogador da competição");
  });
});

describe("placementFromMatches", () => {
  const m = (matchType: string, a: string, b: string, winnerId: string, status = "Completed") =>
    ({matchType, status, teamAId: a, teamBId: b, winnerId});
  it("ranks podium with third place match", () => {
    const map = placementFromMatches([
      m("Semifinal", "A", "C", "A"), m("Semifinal", "B", "D", "B"),
      m("Final", "A", "B", "A"), m("THIRD_PLACE", "C", "D", "D"),
    ]);
    assert.deepEqual([...map.entries()].sort(), [["A", 1], ["B", 2], ["C", 4], ["D", 3]]);
  });
  it("gives 3 to both semifinal losers without third place match", () => {
    const map = placementFromMatches([
      m("Semifinal", "A", "C", "A"), m("Semifinal", "B", "D", "B"), m("Final", "A", "B", "B"),
      m("Quarterfinal", "E", "C", "C"),
    ]);
    assert.deepEqual([...map.entries()].sort(), [["A", 2], ["B", 1], ["C", 3], ["D", 3]]);
  });
  it("ignores unfinished matches", () => {
    assert.equal(placementFromMatches([m("Final", "A", "B", "", "Scheduled")]).size, 0);
  });
});

describe("sameFields", () => {
  it("ignores key order inside nested objects and fields outside the list", () => {
    const a = {phase: "open", leaders: [{uid: "a", pct: 60}], updatedAt: 1};
    const b = {leaders: [{pct: 60, uid: "a"}], phase: "open", updatedAt: 2};
    assert.equal(sameFields(a, b, ["phase", "leaders"]), true);
  });
  it("detects a changed value, a reordered array and a missing doc", () => {
    const a = {leaders: [{uid: "a"}, {uid: "b"}]};
    assert.equal(sameFields(a, {leaders: [{uid: "b"}, {uid: "a"}]}, ["leaders"]), false);
    assert.equal(sameFields({voterCount: 1}, {voterCount: 2}, ["voterCount"]), false);
    assert.equal(sameFields(undefined, {voterCount: 0}, ["voterCount"]), false);
  });
  it("treats a missing field as different from null", () => {
    assert.equal(sameFields({}, {closedBy: null}, ["closedBy"]), false);
  });
});

describe("votingClosedMessage", () => {
  const base = {awardLabel: "Melhor jogador da competição", categoryName: "Masculino Open"};
  it("names the single winner and the 2-hour auto announce", () => {
    const m = votingClosedMessage({...base, winnerNames: ["Ana"], sharedPrize: false});
    assert.equal(m.title, "Votação encerrada: Melhor jogador da competição");
    assert.match(m.body, /Masculino Open/);
    assert.match(m.body, /Ana/);
    assert.match(m.body, /2 horas/);
  });
  it("announces a tie with a shared prize", () => {
    const m = votingClosedMessage({...base, winnerNames: ["Ana", "Bia", "Caio"], sharedPrize: true});
    assert.match(m.body, /empate entre Ana, Bia e Caio/);
    assert.match(m.body, /prêmio será dividido/);
  });
  it("says when nobody voted", () => {
    const m = votingClosedMessage({...base, winnerNames: [], sharedPrize: false});
    assert.match(m.body, /sem votos/);
  });
});

describe("recountKey", () => {
  const base = {phase: "open" as const, latestBallotMs: 1000, ballotCount: 3, placement: new Map([["tA", 1], ["tB", 2]])};
  it("is stable regardless of placement insertion order", () => {
    assert.equal(recountKey(base), recountKey({...base, placement: new Map([["tB", 2], ["tA", 1]])}));
  });
  it("changes with a newer ballot, a removed ballot, the phase or a new placement", () => {
    const key = recountKey(base);
    assert.notEqual(recountKey({...base, latestBallotMs: 1001}), key);
    assert.notEqual(recountKey({...base, ballotCount: 2}), key);
    assert.notEqual(recountKey({...base, phase: "final_stretch"}), key);
    assert.notEqual(recountKey({...base, placement: new Map([["tA", 1], ["tB", 2], ["tC", 3]])}), key);
  });
});
