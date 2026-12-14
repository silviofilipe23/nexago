import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {HttpsError} from "firebase-functions/v2/https";
import {extraQualifiersIssue} from "./category-bracket-builders";
import {
  assertExtraQualifiers,
  buildBracketMatchDrafts,
  resolveExtraQualifiers,
} from "./organizer-category-ops";
import {categoryMetaOf} from "./draw-sessions";

/**
 * Modo "N por grupo + os melhores X-ésimos" (`extraQualifiers`): com X > 0,
 * `qualifiersPerGroup` = Q é a colocação das vagas extras — 2 por grupo + os 4
 * melhores 3ºs é Q 3, X 4 (o formato do 6º Bolo de Cenoura).
 */

const groupsOf = (sizes: number[]) =>
  sizes.map((size, g) => {
    const id = String.fromCharCode(65 + g);
    return {id, teamIds: Array.from({length: size}, (_, i) => `${id.toLowerCase()}${i + 1}`)};
  });

describe("extraQualifiersIssue", () => {
  it("aceita 6 grupos × 2 + 4 melhores 3ºs (16) e 3 grupos × 1 + 1 melhor 2º (4)", () => {
    assert.equal(extraQualifiersIssue(3, 4, groupsOf([5, 5, 5, 6, 6, 6])), null);
    assert.equal(extraQualifiersIssue(2, 1, groupsOf([4, 4, 4])), null);
  });

  it("recusa total fora de potência de 2", () => {
    assert.equal(extraQualifiersIssue(3, 3, groupsOf([5, 5, 5, 6, 6, 6])), "extra_qualifiers_unbalanced");
  });

  it("recusa X fora de 1…grupos−1 e Q < 2", () => {
    assert.equal(extraQualifiersIssue(3, 0, groupsOf([5, 5])), "invalid_extra_qualifiers");
    assert.equal(extraQualifiersIssue(3, 2, groupsOf([5, 5])), "invalid_extra_qualifiers");
    assert.equal(extraQualifiersIssue(1, 1, groupsOf([5, 5, 5])), "invalid_extra_qualifiers");
    assert.equal(extraQualifiersIssue(2.5, 1, groupsOf([5, 5, 5])), "invalid_extra_qualifiers");
  });

  it("recusa grupo sem os classificados diretos ou sem Q-ésimas suficientes", () => {
    // 2 diretos num grupo de 1 dupla.
    assert.equal(extraQualifiersIssue(3, 4, groupsOf([5, 5, 5, 6, 6, 1])), "extra_qualifiers_group_too_small");
    // 6 × 2 + 4 terceiros, mas só 3 grupos têm um 3º.
    assert.equal(extraQualifiersIssue(3, 4, groupsOf([2, 2, 2, 6, 6, 6])), "extra_qualifiers_group_too_small");
  });
});

describe("buildBracketMatchDrafts com vagas extras", () => {
  const groups = groupsOf([5, 5, 5, 6, 6, 6]);
  const teamIds = groups.flatMap((g) => g.teamIds);

  it("monta as oitavas do Bolo de Cenoura: 1ºs, 2ºs e os 4 melhores 3ºs na chave padrão", () => {
    const drafts = buildBracketMatchDrafts({
      format: "groups_knockout",
      teamIds,
      groups,
      qualifiersPerGroup: 3,
      extraQualifiers: 4,
    });
    const first = drafts.filter((m) => !m.isGroupMatch && m.round === 1);
    assert.deepEqual(first.map((m) => [m.teamAQualifier, m.teamBQualifier]), [
      [{place: 1, rank: 1}, {place: 3, rank: 4}],
      [{place: 2, rank: 2}, {place: 2, rank: 3}],
      [{place: 1, rank: 4}, {place: 3, rank: 1}],
      [{place: 1, rank: 5}, {place: 2, rank: 6}],
      [{place: 1, rank: 2}, {place: 3, rank: 3}],
      [{place: 2, rank: 1}, {place: 2, rank: 4}],
      [{place: 1, rank: 3}, {place: 3, rank: 2}],
      [{place: 1, rank: 6}, {place: 2, rank: 5}],
    ]);
    assert.equal(first[0]!.teamADescription, "1º · melhor campanha");
    assert.equal(first[0]!.teamBDescription, "3º · 4ª melhor campanha");
    // 16 classificados sem folga: oitavas, quartas, semis, final e 3º lugar.
    const knockout = drafts.filter((m) => !m.isGroupMatch);
    assert.equal(knockout.length, 16);
    assert.equal(drafts.filter((m) => m.isGroupMatch).length, 75);
  });

  it("sem vagas extras, Q 3 em 6 grupos continua o modo por grupo de antes", () => {
    const drafts = buildBracketMatchDrafts({format: "groups_knockout", teamIds, groups, qualifiersPerGroup: 2});
    const first = drafts.filter((m) => !m.isGroupMatch && m.round === 1);
    assert.ok(first.every((m) => (m.teamAQualifier as {place?: number})?.place !== 3));
  });

  it("melhores campanhas vence as vagas extras", () => {
    assert.equal(
      resolveExtraQualifiers("groups_knockout", {overallQualifiers: 16, extraQualifiers: 4}, undefined),
      0,
    );
  });
});

describe("resolveExtraQualifiers", () => {
  it("só existe no grupos + mata-mata", () => {
    assert.equal(resolveExtraQualifiers("single_elimination", {extraQualifiers: 4}, {extraQualifiers: 4}), 0);
  });

  it("com `bracketConfig`, só ele decide; sem ele, vale a categoria", () => {
    assert.equal(resolveExtraQualifiers("groups_knockout", {qualifiersPerGroup: 3, extraQualifiers: 4}, undefined), 4);
    assert.equal(resolveExtraQualifiers("groups_knockout", {qualifiersPerGroup: 2}, {extraQualifiers: 4}), 0);
    assert.equal(resolveExtraQualifiers("groups_knockout", undefined, {extraQualifiers: 4}), 4);
    assert.equal(resolveExtraQualifiers("groups_knockout", undefined, {extraQualifiers: "4"}), 0);
  });

  it("valor malformado mandado pelo cliente é recusado", () => {
    for (const raw of ["4", -1, 1.5, true]) {
      assert.throws(
        () => resolveExtraQualifiers("groups_knockout", {extraQualifiers: raw}, undefined),
        (err: unknown) => (err as {code?: string}).code === "invalid-argument",
      );
    }
  });
});

describe("assertExtraQualifiers", () => {
  it("recusa com failed-precondition e o motivo em `details`", () => {
    try {
      assertExtraQualifiers(3, 3, groupsOf([5, 5, 5, 6, 6, 6]));
      assert.fail("deveria recusar");
    } catch (e) {
      assert.ok(e instanceof HttpsError);
      assert.equal(e.code, "failed-precondition");
      assert.equal((e.details as {reason?: string}).reason, "extra_qualifiers_unbalanced");
      assert.match(e.message, /15 classificados/);
    }
  });

  it("deixa passar o formato do Bolo de Cenoura", () => {
    assert.doesNotThrow(() => assertExtraQualifiers(3, 4, groupsOf([5, 5, 5, 6, 6, 6])));
  });
});

describe("sorteio ao vivo", () => {
  it("a sessão lê as vagas extras da categoria", () => {
    const tournament = (category: Record<string, unknown>) => ({categories: [{id: "cat", ...category}]});
    assert.equal(categoryMetaOf(tournament({qualifiersPerGroup: 3, extraQualifiers: 4}), "cat").extraQualifiers, 4);
    assert.equal(categoryMetaOf(tournament({qualifiersPerGroup: 2}), "cat").extraQualifiers, 0);
    assert.equal(
      categoryMetaOf(tournament({overallQualifiers: 16, extraQualifiers: 4}), "cat").extraQualifiers,
      0,
    );
  });
});
