import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {HttpsError} from "firebase-functions/v2/https";
import {
  assertOverallQualifiers,
  buildBracketMatchDrafts,
  resolveOverallQualifiers,
} from "./organizer-category-ops";
import {categoryMetaOf} from "./draw-sessions";

/**
 * Fiação do modo "melhores campanhas" na geração de chave: de onde o total vem,
 * quando ele é recusado e se chega ao builder. As regras da chave em si têm
 * teste próprio (`groups-knockout-overall`).
 */

describe("resolveOverallQualifiers", () => {
  it("só existe no grupos + mata-mata", () => {
    for (const format of ["single_elimination", "double_elimination", "round_robin", "king_of_court"]) {
      assert.equal(resolveOverallQualifiers(format, {overallQualifiers: 16}, {overallQualifiers: 16}), 0);
    }
  });

  it("com `bracketConfig`, só ele decide — o cliente antigo manda sem o campo e continua por grupo", () => {
    assert.equal(resolveOverallQualifiers("groups_knockout", {overallQualifiers: 16}, undefined), 16);
    assert.equal(
      resolveOverallQualifiers("groups_knockout", {qualifiersPerGroup: 2}, {overallQualifiers: 16}),
      0,
    );
    assert.equal(
      resolveOverallQualifiers("groups_knockout", {overallQualifiers: 0}, {overallQualifiers: 16}),
      0,
    );
  });

  it("sem `bracketConfig`, vale o que a categoria guarda", () => {
    assert.equal(resolveOverallQualifiers("groups_knockout", undefined, {overallQualifiers: 8}), 8);
    assert.equal(resolveOverallQualifiers("groups_knockout", undefined, {qualifiersPerGroup: 2}), 0);
    assert.equal(resolveOverallQualifiers("groups_knockout", undefined, null), 0);
  });

  it("total malformado mandado pelo cliente é recusado, não vira modo por grupo em silêncio", () => {
    for (const raw of ["16", -4, Number.NaN, 2.5, true]) {
      assert.throws(
        () => resolveOverallQualifiers("groups_knockout", {overallQualifiers: raw}, undefined),
        (err: unknown) => (err as {code?: string}).code === "invalid-argument",
        `deveria recusar ${String(raw)}`,
      );
    }
    assert.equal(resolveOverallQualifiers("groups_knockout", {overallQualifiers: null}, undefined), 0);
  });

  it("valor guardado na categoria que não é total positivo vale como por grupo", () => {
    for (const raw of ["16", null, -4, Number.NaN]) {
      assert.equal(resolveOverallQualifiers("groups_knockout", undefined, {overallQualifiers: raw}), 0);
    }
  });
});

describe("assertOverallQualifiers", () => {
  const reasonOf = (run: () => void): string | undefined => {
    try {
      run();
    } catch (e) {
      assert.ok(e instanceof HttpsError);
      assert.equal(e.code, "failed-precondition");
      return (e.details as {reason?: string}).reason;
    }
    return undefined;
  };

  it("deixa passar o total que fecha a chave e cabe nas duplas", () => {
    assert.equal(reasonOf(() => assertOverallQualifiers(16, 33)), undefined);
  });

  it("recusa total fora de potência de 2 e total maior que o número de duplas", () => {
    assert.equal(reasonOf(() => assertOverallQualifiers(12, 33)), "invalid_overall_qualifiers");
    assert.equal(reasonOf(() => assertOverallQualifiers(32, 20)), "overall_qualifiers_exceed_teams");
  });
});

describe("fiação até o builder e o sorteio ao vivo", () => {
  const groups = [
    {id: "A", teamIds: ["a1", "a2", "a3"]},
    {id: "B", teamIds: ["b1", "b2", "b3"]},
    {id: "C", teamIds: ["c1", "c2", "c3"]},
  ];
  const teamIds = groups.flatMap((g) => g.teamIds);

  it("o dispatch repassa o total: mata-mata com vagas por campanha geral", () => {
    const drafts = buildBracketMatchDrafts({
      format: "groups_knockout",
      teamIds,
      groups,
      qualifiersPerGroup: 2,
      overallQualifiers: 4,
    });
    const first = drafts.filter((m) => !m.isGroupMatch && m.round === 1);
    assert.deepEqual(
      first.map((m) => [m.teamADescription, m.teamBDescription]),
      [["Melhor campanha", "4ª melhor campanha"], ["2ª melhor campanha", "3ª melhor campanha"]],
    );
  });

  it("sem o total, o dispatch segue no modo por grupo", () => {
    const drafts = buildBracketMatchDrafts({format: "groups_knockout", teamIds, groups, qualifiersPerGroup: 2});
    assert.ok(drafts.every((m) => !(m.teamADescription ?? "").endsWith("melhor campanha") ||
      (m.teamADescription ?? "").includes("º")));
  });

  it("a sessão do sorteio lê o total da categoria", () => {
    const tournament = (category: Record<string, unknown>) => ({categories: [{id: "cat", ...category}]});
    assert.equal(categoryMetaOf(tournament({overallQualifiers: 16}), "cat").overallQualifiers, 16);
    assert.equal(categoryMetaOf(tournament({qualifiersPerGroup: 3}), "cat").overallQualifiers, 0);
  });
});
