import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {
  buildGroupsKnockoutMatches,
  isOverallQualifierSlot,
  overallCompatQualifiersPerGroup,
  overallQualifierDescription,
  overallQualifiersIssue,
  type KnockoutQualifierSlot,
  type MatchDraft,
} from "./category-bracket-builders";
import {
  avoidGroupRematches,
  computePoolTable,
  planKnockoutSlotFill,
  rankOverallAcrossGroups,
  rankQualifiersAcrossGroups,
  teamIdForQualifier,
  type GroupMatchData,
  type GroupPreview,
  type KnockoutSlotState,
} from "./group-standings";

function groupsOf(sizes: number[]): GroupPreview[] {
  let next = 1;
  return sizes.map((size, i) => ({
    id: String.fromCharCode(65 + i),
    teamIds: Array.from({length: size}, () => `t${next++}`),
  }));
}

function knockoutOf(matches: MatchDraft[]): MatchDraft[] {
  return matches
    .filter((m) => !m.isGroupMatch)
    .sort((a, b) => a.round - b.round || a.matchNumber - b.matchNumber);
}

/** Jogo de grupo concluído, placar por pontos (um set). */
function game(poolId: string, winner: string, loser: string, winPts: number, losePts: number): GroupMatchData {
  return {
    poolId,
    teamAId: winner,
    teamBId: loser,
    winnerId: winner,
    status: "Completed",
    isGroupMatch: true,
    sets: [{a: winPts, b: losePts}],
  };
}

describe("overallQualifierDescription", () => {
  it("a melhor campanha não leva ordinal; as demais levam o ordinal feminino", () => {
    assert.equal(overallQualifierDescription({overall: 1}), "Melhor campanha");
    assert.equal(overallQualifierDescription({overall: 2}), "2ª melhor campanha");
    assert.equal(overallQualifierDescription({overall: 16}), "16ª melhor campanha");
  });
});

describe("overallQualifiersIssue", () => {
  it("aceita potência de 2 até o número de duplas", () => {
    for (const k of [2, 4, 8, 16, 32]) assert.equal(overallQualifiersIssue(k, 33), null);
  });

  it("recusa o que não fecha a chave sem folgas", () => {
    for (const k of [1, 3, 6, 12, 18, 2.5, Number.NaN]) {
      assert.equal(overallQualifiersIssue(k, 33), "invalid_overall_qualifiers", String(k));
    }
  });

  it("recusa mais classificados do que duplas", () => {
    assert.equal(overallQualifiersIssue(16, 15), "overall_qualifiers_exceed_teams");
    assert.equal(overallQualifiersIssue(16, 16), null);
  });
});

describe("overallCompatQualifiersPerGroup", () => {
  it("é o teto de K ÷ grupos — o número que o app antigo mostra por grupo", () => {
    assert.equal(overallCompatQualifiersPerGroup(16, groupsOf([6, 6, 6, 5, 5, 5])), 3);
    assert.equal(overallCompatQualifiersPerGroup(8, groupsOf([4, 4, 4, 4])), 2);
    assert.equal(overallCompatQualifiersPerGroup(4, groupsOf([5, 5, 5])), 2);
  });

  it("nunca passa do tamanho do menor grupo nem cai abaixo de 1", () => {
    assert.equal(overallCompatQualifiersPerGroup(16, groupsOf([8, 8, 2])), 2);
    assert.equal(overallCompatQualifiersPerGroup(2, groupsOf([4, 4, 4, 4])), 1);
  });
});

describe("buildGroupsKnockoutMatches · melhores campanhas", () => {
  const groups = groupsOf([6, 6, 6, 5, 5, 5]);
  const teamIds = groups.flatMap((g) => g.teamIds);

  it("33 duplas em 6 grupos, 16 melhores: oitavas cheias, 1×16, 2×15… na ordem da chave", () => {
    const all = buildGroupsKnockoutMatches(teamIds, groups, 2, 16);
    const knockout = knockoutOf(all);
    const first = knockout.filter((m) => m.round === 1);

    assert.deepEqual(
      first.map((m) => [m.teamAQualifier, m.teamBQualifier]),
      [
        [{overall: 1}, {overall: 16}],
        [{overall: 8}, {overall: 9}],
        [{overall: 4}, {overall: 13}],
        [{overall: 5}, {overall: 12}],
        [{overall: 2}, {overall: 15}],
        [{overall: 7}, {overall: 10}],
        [{overall: 3}, {overall: 14}],
        [{overall: 6}, {overall: 11}],
      ],
    );
    assert.deepEqual(
      [first[0]!.teamADescription, first[0]!.teamBDescription],
      ["Melhor campanha", "16ª melhor campanha"],
    );
    // 8 oitavas + 4 quartas + 2 semis + final + 3º lugar, sem nenhuma folga.
    assert.equal(knockout.length, 16);
    assert.ok(first.every((m) => m.teamAQualifier && m.teamBQualifier));
    assert.ok(knockout.every((m) => m.teamAId === "" && m.teamBId === ""));
  });

  it("a fase de grupos é a mesma do modo por grupo, e o mata-mata continua a numeração", () => {
    const perGroup = buildGroupsKnockoutMatches(teamIds, groups, 2).filter((m) => m.isGroupMatch);
    const all = buildGroupsKnockoutMatches(teamIds, groups, 2, 16);
    const groupStage = all.filter((m) => m.isGroupMatch);
    assert.deepEqual(groupStage, perGroup);
    assert.equal(groupStage.length, 75);
    assert.equal(Math.min(...knockoutOf(all).map((m) => m.matchNumber)), 76);
  });

  it("toda vaga do mata-mata é por campanha geral, cada posição uma vez só", () => {
    const first = knockoutOf(buildGroupsKnockoutMatches(teamIds, groups, 2, 8)).filter((m) => m.round === 1);
    const slots = first.flatMap((m) => [m.teamAQualifier!, m.teamBQualifier!]);
    assert.ok(slots.every(isOverallQualifierSlot));
    assert.deepEqual(
      slots.map((s) => (s as {overall: number}).overall).sort((a, b) => a - b),
      [1, 2, 3, 4, 5, 6, 7, 8],
    );
  });

  it("sem `overallQualifiers` (ou 0) nada muda no modo por grupo", () => {
    assert.deepEqual(
      buildGroupsKnockoutMatches(teamIds, groups, 2, 0),
      buildGroupsKnockoutMatches(teamIds, groups, 2),
    );
  });
});

describe("rankOverallAcrossGroups", () => {
  it("um 3º de um grupo passa na frente de um 2º de outro quando a campanha é melhor", () => {
    const groups: GroupPreview[] = [
      {id: "A", teamIds: ["a1", "a2", "a3", "a4"]},
      {id: "B", teamIds: ["b1", "b2", "b3", "b4"]},
    ];
    const matches = [
      // A: ciclo no topo — a1, a2 e a3 com 2 vitórias; a4 perde todas.
      game("A", "a1", "a2", 21, 10), game("A", "a2", "a3", 21, 15), game("A", "a3", "a1", 21, 19),
      game("A", "a1", "a4", 21, 5), game("A", "a2", "a4", 21, 5), game("A", "a3", "a4", 21, 5),
      // B: escada — b1 3 vitórias, b2 2, b3 1, b4 0; b2 vence sempre por pouco.
      game("B", "b1", "b2", 21, 19), game("B", "b1", "b3", 21, 19), game("B", "b1", "b4", 21, 19),
      game("B", "b2", "b3", 21, 19), game("B", "b2", "b4", 21, 19), game("B", "b3", "b4", 21, 19),
    ];
    const overall = rankOverallAcrossGroups(groups, matches);
    assert.equal(overall.length, 8);
    assert.equal(overall[0], "b1");
    // a2 terminou em 3º do A (2 vitórias, saldo +11); b2 em 2º do B (2 vitórias, saldo +2).
    const byPlace = rankQualifiersAcrossGroups(groups, matches);
    assert.deepEqual(byPlace.get(3), ["a2", "b3"]);
    assert.ok(byPlace.get(2)!.includes("b2"));
    assert.ok(overall.indexOf("a2") < overall.indexOf("b2"));
  });

  it("grupos de tamanhos diferentes: compara por MÉDIA, não por total", () => {
    const uneven: GroupPreview[] = [
      {id: "A", teamIds: ["a1", "a2", "a3", "a4"]},
      {id: "B", teamIds: ["b1", "b2", "b3"]},
    ];
    const matches = [
      // a1: 3 vitórias em 3, média de saldo +2.
      game("A", "a1", "a2", 21, 19), game("A", "a1", "a3", 21, 19), game("A", "a1", "a4", 21, 19),
      game("A", "a2", "a3", 21, 10), game("A", "a2", "a4", 21, 10), game("A", "a3", "a4", 21, 10),
      // b1: 2 vitórias em 2, média de saldo +5 — menos vitórias no TOTAL.
      game("B", "b1", "b2", 21, 16), game("B", "b1", "b3", 21, 16), game("B", "b2", "b3", 21, 10),
    ];
    assert.deepEqual(rankOverallAcrossGroups(uneven, matches).slice(0, 2), ["b1", "a1"]);
  });

  it("empate total: melhor colocação no próprio grupo, depois a ordem dos grupos", () => {
    const two: GroupPreview[] = [
      {id: "A", teamIds: ["a1", "a2"]},
      {id: "B", teamIds: ["b1", "b2"]},
    ];
    const matches = [game("A", "a1", "a2", 21, 15), game("B", "b1", "b2", 21, 15)];
    assert.deepEqual(rankOverallAcrossGroups(two, matches), ["a1", "b1", "a2", "b2"]);
  });

  it("duplas do mesmo grupo nunca invertem a tabela do grupo (confronto direto vale antes dos pontos feitos)", () => {
    const groups: GroupPreview[] = [
      {id: "A", teamIds: ["x", "y", "z", "w"]},
      {id: "B", teamIds: ["b1", "b2", "b3", "b4"]},
    ];
    const matches = [
      // x e y: 2 vitórias e saldo +2 cada; x venceu o confronto direto, y fez mais pontos (64 × 52).
      game("A", "x", "y", 21, 19), game("A", "x", "w", 21, 19), game("A", "z", "x", 12, 10),
      game("A", "y", "z", 21, 19), game("A", "y", "w", 24, 22), game("A", "w", "z", 21, 10),
      game("B", "b1", "b2", 21, 19), game("B", "b1", "b3", 21, 19), game("B", "b1", "b4", 21, 19),
      game("B", "b2", "b3", 21, 19), game("B", "b2", "b4", 21, 19), game("B", "b3", "b4", 21, 19),
    ];
    const tableA = computePoolTable("A", groups[0]!.teamIds, matches).map((row) => row.teamId);
    assert.deepEqual(tableA.slice(0, 2), ["x", "y"]);

    const overall = rankOverallAcrossGroups(groups, matches);

    assert.ok(overall.indexOf("x") < overall.indexOf("y"));
    for (const group of groups) {
      const table = computePoolTable(group.id, group.teamIds, matches).map((row) => row.teamId);
      assert.deepEqual(overall.filter((id) => group.teamIds.includes(id)), table);
    }
  });

  it("a vaga `{overall: n}` lê a n-ésima da classificação geral", () => {
    const overall = ["x", "y", "z"];
    assert.equal(teamIdForQualifier({overall: 1}, new Map(), new Map(), overall), "x");
    assert.equal(teamIdForQualifier({overall: 3}, new Map(), new Map(), overall), "z");
    assert.equal(teamIdForQualifier({overall: 4}, new Map(), new Map(), overall), null);
  });
});

describe("preenchimento das vagas por campanha geral", () => {
  const state = (over: Partial<KnockoutSlotState>): KnockoutSlotState => ({
    teamAId: "",
    teamBId: "",
    a: null,
    b: null,
    started: false,
    drift: null,
    ...over,
  });
  const resolver = (order: string[]) => (slot: KnockoutQualifierSlot): string | null =>
    teamIdForQualifier(slot, new Map(), new Map(), order);

  it("primeiro preenchimento põe 1×4 e 2×3 nas vagas", () => {
    const states = [
      state({a: {overall: 1}, b: {overall: 4}}),
      state({a: {overall: 2}, b: {overall: 3}}),
    ];
    assert.deepEqual(planKnockoutSlotFill(states, resolver(["w", "x", "y", "z"])), [
      {teamAId: "w", teamBId: "z"},
      {teamAId: "x", teamBId: "y"},
    ]);
  });

  it("correção de placar antes do mata-mata começar refaz as vagas", () => {
    const states = [
      state({teamAId: "w", teamBId: "z", a: {overall: 1}, b: {overall: 4}}),
      state({teamAId: "x", teamBId: "y", a: {overall: 2}, b: {overall: 3}}),
    ];
    assert.deepEqual(planKnockoutSlotFill(states, resolver(["x", "w", "y", "z"])), [
      {teamAId: "x"},
      {teamAId: "w"},
    ]);
  });

  it("depois que o mata-mata começou ninguém é movido: só o aviso de vaga desatualizada", () => {
    const states = [
      state({teamAId: "w", teamBId: "z", a: {overall: 1}, b: {overall: 4}, started: true}),
      state({teamAId: "x", teamBId: "y", a: {overall: 2}, b: {overall: 3}}),
    ];
    assert.deepEqual(planKnockoutSlotFill(states, resolver(["x", "w", "y", "z"])), [
      {qualifierDrift: {teamAId: "x"}},
      {qualifierDrift: {teamAId: "w"}},
    ]);
  });

  it("a ordem é exata: o ajuste de reencontro de grupo não mexe nas vagas por campanha geral", () => {
    const groups: GroupPreview[] = [
      {id: "A", teamIds: ["a1", "a2"]},
      {id: "B", teamIds: ["b1", "b2"]},
    ];
    const ranked = new Map([[1, ["a1", "b1"]], [2, ["a2", "b2"]]]);
    // 1ª × 4ª da geral podem ser do mesmo grupo: fica como está.
    const pairs = [
      {a: {overall: 1}, b: {overall: 4}},
      {a: {overall: 2}, b: {overall: 3}},
    ];
    assert.deepEqual(avoidGroupRematches(ranked, pairs, groups), ranked);
  });
});
