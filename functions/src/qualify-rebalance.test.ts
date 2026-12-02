import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {
  planLevelDistribution,
  rankForMain,
  sameMoves,
  qualifySwapCheck,
  type RebalanceEntry,
} from "./qualify-rebalance";

function entry(id: string, side: "main" | "qualify", points: number | null, extra: Partial<RebalanceEntry> = {}): RebalanceEntry {
  return {registrationId: id, side, points, rating: null, createdAtMs: null, ...extra};
}

describe("remanejamento por nível: ranking", () => {
  it("pontos decrescentes, sem nível por último", () => {
    const ranked = rankForMain([entry("a", "qualify", 6), entry("b", "main", null), entry("c", "main", 10)]);
    assert.deepEqual(ranked.map((e) => e.registrationId), ["c", "a", "b"]);
  });

  it("rating desempata os pontos", () => {
    const ranked = rankForMain([
      entry("a", "main", 8, {rating: 1400}),
      entry("b", "qualify", 8, {rating: 1600}),
      entry("c", "main", 8),
    ]);
    assert.deepEqual(ranked.map((e) => e.registrationId), ["b", "a", "c"]);
  });

  it("empate total: quem já está na principal fica, depois quem se inscreveu antes", () => {
    const ranked = rankForMain([
      entry("q-cedo", "qualify", 8, {createdAtMs: 1}),
      entry("m", "main", 8, {createdAtMs: 9}),
      entry("q-tarde", "qualify", 8, {createdAtMs: 5}),
    ]);
    assert.deepEqual(ranked.map((e) => e.registrationId), ["m", "q-cedo", "q-tarde"]);
  });
});

describe("remanejamento por nível: distribuição", () => {
  it("as mais fortes ocupam as vagas diretas e as demais descem", () => {
    const plan = planLevelDistribution({
      entries: [
        entry("m1", "main", 6), entry("m2", "main", 12),
        entry("q1", "qualify", 14), entry("q2", "qualify", 4),
      ],
      mainCapacity: 2,
      qualifyCapacity: 4,
    });
    assert.equal(plan.ok, true);
    assert.deepEqual(plan.ok && plan.moves, [
      {registrationId: "q1", toSide: "main"},
      {registrationId: "m1", toSide: "qualify"},
    ]);
  });

  it("já distribuída: nada a mover", () => {
    const plan = planLevelDistribution({
      entries: [entry("m1", "main", 12), entry("q1", "qualify", 4)],
      mainCapacity: 1,
      qualifyCapacity: 4,
    });
    assert.deepEqual(plan.ok && plan.moves, []);
  });

  it("principal sem limite de vagas: recusa em vez de esvaziar o qualify", () => {
    const plan = planLevelDistribution({
      entries: [entry("m1", "main", 4), entry("q1", "qualify", 12)],
      mainCapacity: null,
      qualifyCapacity: 4,
    });
    assert.equal(!plan.ok && plan.reason, "main_no_capacity");
  });

  it("recusa quando o resto não cabe no qualify", () => {
    const plan = planLevelDistribution({
      entries: [entry("a", "main", 9), entry("b", "main", 8), entry("c", "qualify", 7), entry("d", "qualify", 6)],
      mainCapacity: 1,
      qualifyCapacity: 2,
    });
    assert.equal(!plan.ok && plan.reason, "qualify_full");
  });

  it("compara planos sem depender da ordem", () => {
    const a = [{registrationId: "x", toSide: "main" as const}, {registrationId: "y", toSide: "qualify" as const}];
    assert.equal(sameMoves(a, [...a].reverse()), true);
    assert.equal(sameMoves(a, [a[0]!]), false);
    assert.equal(sameMoves(a, [{...a[0]!}, {registrationId: "y", toSide: "main"}]), false);
    assert.equal(sameMoves(a, [a[0]!, a[0]!]), false, "repetida não conta como a outra");
  });
});

describe("remanejamento por nível: troca", () => {
  const tournament = {
    categories: [{id: "open", maxTeams: 2}, {id: "open-q", maxTeams: 2}, {id: "inic"}],
    qualify: {"open-q": {mainCategoryId: "open", spots: 2, directSpots: 2}},
  };

  it("uma da principal com uma do qualify", () => {
    const check = qualifySwapCheck({tournament, a: {categoryId: "open"}, b: {categoryId: "open-q"}});
    assert.equal(check.ok, true);
    assert.equal(check.ok && check.a.toCategoryId, "open-q");
    assert.equal(check.ok && check.b.toCategoryId, "open");
  });

  it("recusa duas do mesmo lado", () => {
    const check = qualifySwapCheck({tournament, a: {categoryId: "open"}, b: {categoryId: "open"}});
    assert.equal(!check.ok && check.reason, "not_counterparts");
  });

  it("recusa categoria sem qualify", () => {
    const check = qualifySwapCheck({tournament, a: {categoryId: "inic"}, b: {categoryId: "open-q"}});
    assert.equal(!check.ok && check.reason, "not_linked");
  });

  it("recusa quando uma delas é vaga conquistada no qualify", () => {
    const check = qualifySwapCheck({tournament, a: {categoryId: "open", createdVia: "qualify"}, b: {categoryId: "open-q"}});
    assert.equal(!check.ok && check.reason, "promoted");
  });
});
