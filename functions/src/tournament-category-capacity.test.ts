import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {
  findCategoryIndex,
  planCategoryCapacityExpansion,
  planCategoryCapacityShift,
  planCategoryCapacityShrink,
  resolveCategoryCapacity,
} from "./tournament-category-capacity";

describe("findCategoryIndex", () => {
  const categories = [
    {id: "cat-a", categoryName: "Masculina A"},
    {categoryId: "cat-b", name: "Masculina B"},
    {id: "cat-c"},
  ];

  it("acha por id, categoryId, categoryName e name", () => {
    assert.equal(findCategoryIndex(categories, "cat-a"), 0);
    assert.equal(findCategoryIndex(categories, "Masculina A"), 0);
    assert.equal(findCategoryIndex(categories, "cat-b"), 1);
    assert.equal(findCategoryIndex(categories, "Masculina B"), 1);
    assert.equal(findCategoryIndex(categories, "cat-c"), 2);
  });

  it("ignora espaços em volta da chave", () => {
    assert.equal(findCategoryIndex(categories, "  Masculina A  "), 0);
  });

  it("devolve -1 sem categoria, com chave vazia ou com array inválido", () => {
    assert.equal(findCategoryIndex(categories, "cat-z"), -1);
    assert.equal(findCategoryIndex(categories, "   "), -1);
    assert.equal(findCategoryIndex(undefined, "cat-a"), -1);
    assert.equal(findCategoryIndex(["texto solto"], "cat-a"), -1);
  });
});

describe("resolveCategoryCapacity", () => {
  it("prefere maxTeams e aceita número em texto", () => {
    assert.equal(resolveCategoryCapacity({maxTeams: 16, spotsTotal: 8}), 16);
    assert.equal(resolveCategoryCapacity({maxTeams: "12"}), 12);
  });

  it("cai para o próximo campo quando o anterior não é teto declarado", () => {
    assert.equal(resolveCategoryCapacity({maxTeams: 0, spotsTotal: 16}), 16);
    assert.equal(resolveCategoryCapacity({spots: 10}), 10);
    assert.equal(resolveCategoryCapacity({spotsLeft: 6}), 6);
  });

  it("devolve null quando a categoria não declara teto", () => {
    assert.equal(resolveCategoryCapacity({}), null);
    assert.equal(resolveCategoryCapacity(null), null);
    assert.equal(resolveCategoryCapacity({maxTeams: -3}), null);
  });
});

describe("planCategoryCapacityExpansion", () => {
  it("sobe o teto em 1 e devolve o array inteiro já corrigido", () => {
    const categories = [
      {id: "cat-a", maxTeams: 16, spotsTotal: 16, entryFee: 100},
      {id: "cat-b", maxTeams: 8, spotsTotal: 8},
    ];
    const plan = planCategoryCapacityExpansion({
      categories,
      categoryKey: "cat-a",
      occupied: 16,
    });
    assert.ok(plan);
    assert.equal(plan.index, 0);
    assert.equal(plan.from, 16);
    assert.equal(plan.to, 17);
    assert.deepEqual(plan.categories, [
      {id: "cat-a", maxTeams: 17, spotsTotal: 17, entryFee: 100},
      {id: "cat-b", maxTeams: 8, spotsTotal: 8},
    ]);
  });

  it("não muta o array recebido", () => {
    const categories = [{id: "cat-a", maxTeams: 16, spotsTotal: 16}];
    planCategoryCapacityExpansion({
      categories,
      categoryKey: "cat-a",
      occupied: 16,
    });
    assert.deepEqual(categories, [{id: "cat-a", maxTeams: 16, spotsTotal: 16}]);
  });

  it("mexe só nos campos de teto que a categoria já declara", () => {
    const plan = planCategoryCapacityExpansion({
      categories: [{id: "cat-a", spotsTotal: 12}],
      categoryKey: "cat-a",
      occupied: 12,
    });
    assert.deepEqual(plan?.categories[0], {id: "cat-a", spotsTotal: 13});
  });

  it("não toca em spotsLeft quando existe outro campo de teto", () => {
    const plan = planCategoryCapacityExpansion({
      categories: [{id: "cat-a", maxTeams: 16, spotsLeft: 16}],
      categoryKey: "cat-a",
      occupied: 16,
    });
    assert.deepEqual(plan?.categories[0], {id: "cat-a", maxTeams: 17, spotsLeft: 16});
  });

  it("usa spotsLeft quando é o único campo de teto do doc legado", () => {
    const plan = planCategoryCapacityExpansion({
      categories: [{id: "cat-a", spotsLeft: 16}],
      categoryKey: "cat-a",
      occupied: 16,
    });
    assert.deepEqual(plan?.categories[0], {id: "cat-a", spotsLeft: 17});
  });

  it("alcança a ocupação real quando a categoria já estourou o teto", () => {
    const plan = planCategoryCapacityExpansion({
      categories: [{id: "cat-a", maxTeams: 16}],
      categoryKey: "cat-a",
      occupied: 18,
    });
    assert.equal(plan?.from, 16);
    assert.equal(plan?.to, 19);
  });

  it("devolve null quando ainda cabe alguém — a vaga extra seria inventada", () => {
    assert.equal(
      planCategoryCapacityExpansion({
        categories: [{id: "cat-a", maxTeams: 16}],
        categoryKey: "cat-a",
        occupied: 15,
      }),
      null,
    );
  });

  it("devolve null sem teto declarado — não há o que lotar", () => {
    assert.equal(
      planCategoryCapacityExpansion({
        categories: [{id: "cat-a"}],
        categoryKey: "cat-a",
        occupied: 40,
      }),
      null,
    );
  });

  it("devolve null quando a categoria sumiu do torneio", () => {
    assert.equal(
      planCategoryCapacityExpansion({
        categories: [{id: "cat-a", maxTeams: 16}],
        categoryKey: "cat-z",
        occupied: 16,
      }),
      null,
    );
  });
});

describe("planCategoryCapacityShrink", () => {
  it("devolve a vaga: teto desce 1 e os campos declarados descem juntos", () => {
    const categories = [{id: "cat-a", maxTeams: 17, spotsTotal: 17}];
    const plan = planCategoryCapacityShrink({
      categories,
      categoryKey: "cat-a",
      occupied: 16,
    });
    assert.equal(plan?.from, 17);
    assert.equal(plan?.to, 16);
    assert.equal(plan?.categories[0].maxTeams, 16);
    assert.equal(plan?.categories[0].spotsTotal, 16);
  });

  it("nunca desce abaixo de quem já está dentro", () => {
    const categories = [{id: "cat-a", maxTeams: 17}];
    // Outra dupla entrou na vaga antes de a devolução rodar: não desce, ninguém é expulso.
    assert.equal(
      planCategoryCapacityShrink({categories, categoryKey: "cat-a", occupied: 17}),
      null,
    );
  });

  it("não mexe no array original", () => {
    const categories = [{id: "cat-a", maxTeams: 17}];
    planCategoryCapacityShrink({categories, categoryKey: "cat-a", occupied: 10});
    assert.equal(categories[0].maxTeams, 17);
  });

  it("categoria sem teto ou inexistente não tem o que devolver", () => {
    assert.equal(
      planCategoryCapacityShrink({
        categories: [{id: "cat-a"}],
        categoryKey: "cat-a",
        occupied: 3,
      }),
      null,
    );
    assert.equal(
      planCategoryCapacityShrink({
        categories: [{id: "cat-a", maxTeams: 8}],
        categoryKey: "cat-z",
        occupied: 3,
      }),
      null,
    );
  });

  it("subir e descer devolve a categoria ao teto original", () => {
    const categories = [{id: "cat-a", maxTeams: 16, spotsTotal: 16}];
    const up = planCategoryCapacityExpansion({
      categories,
      categoryKey: "cat-a",
      occupied: 16,
    });
    assert.equal(up?.to, 17);
    const down = planCategoryCapacityShrink({
      categories: up!.categories,
      categoryKey: "cat-a",
      occupied: 16,
    });
    assert.equal(down?.to, 16);
    assert.equal(down?.categories[0].maxTeams, 16);
    assert.equal(down?.categories[0].spotsTotal, 16);
  });
});

describe("planCategoryCapacityShift", () => {
  it("sobe o teto pela diferença em todos os campos declarados", () => {
    const categories = [{id: "cat-a", maxTeams: 12, spotsTotal: 12, spots: 12}];
    const plan = planCategoryCapacityShift({
      categories,
      categoryKey: "cat-a",
      delta: 4,
      occupied: 10,
    });
    assert.equal(plan?.from, 12);
    assert.equal(plan?.to, 16);
    assert.equal(plan?.index, 0);
    assert.equal(plan?.categories[0].maxTeams, 16);
    assert.equal(plan?.categories[0].spotsTotal, 16);
    assert.equal(plan?.categories[0].spots, 16);
  });

  it("nunca desce abaixo de quem está dentro", () => {
    assert.equal(
      planCategoryCapacityShift({
        categories: [{id: "cat-a", maxTeams: 16}],
        categoryKey: "cat-a",
        delta: -1,
        occupied: 16,
      }),
      null,
    );
  });

  it("desce uma vaga quando há folga", () => {
    const plan = planCategoryCapacityShift({
      categories: [{id: "cat-a", maxTeams: 16}],
      categoryKey: "cat-a",
      delta: -1,
      occupied: 14,
    });
    assert.equal(plan?.to, 15);
  });

  it("sem mudança, sem teto ou sem categoria devolve null", () => {
    assert.equal(
      planCategoryCapacityShift({
        categories: [{id: "cat-a", maxTeams: 16}],
        categoryKey: "cat-a",
        delta: 0,
        occupied: 10,
      }),
      null,
    );
    assert.equal(
      planCategoryCapacityShift({
        categories: [{id: "cat-a"}],
        categoryKey: "cat-a",
        delta: 2,
        occupied: 0,
      }),
      null,
    );
    assert.equal(
      planCategoryCapacityShift({
        categories: [{id: "cat-a", maxTeams: 8}],
        categoryKey: "cat-z",
        delta: 2,
        occupied: 0,
      }),
      null,
    );
  });

  it("não mexe no array original", () => {
    const categories = [{id: "cat-a", maxTeams: 12}];
    planCategoryCapacityShift({categories, categoryKey: "cat-a", delta: 4, occupied: 10});
    assert.equal(categories[0].maxTeams, 12);
  });
});
