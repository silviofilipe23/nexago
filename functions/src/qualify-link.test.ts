import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {
  isQualifyCategory,
  qualifyLinkOfMain,
  qualifyLinkOfQualifier,
  qualifyLinksOf,
  qualifyLinkRegenerationPatch,
} from "./qualify-link";

const categories = [
  {id: "main", categoryName: "Masculino B", maxTeams: 16},
  {id: "qual", categoryName: "Masculino B · Qualify", maxTeams: 16},
];

function tournament(qualify?: Record<string, unknown>, cats: unknown[] = categories) {
  return {categories: cats, ...(qualify ? {qualify} : {})};
}

describe("qualifyLinksOf", () => {
  it("devolve [] para torneio sem qualify", () => {
    assert.deepEqual(qualifyLinksOf(tournament()), []);
  });

  it("aplica defaults aos campos que só o servidor grava", () => {
    const links = qualifyLinksOf(
      tournament({qual: {mainCategoryId: "main", spots: 4, directSpots: 12}}),
    );
    assert.deepEqual(links, [{
      qualifyCategoryId: "qual",
      mainCategoryId: "main",
      spots: 4,
      directSpots: 12,
      promotedCount: 0,
      withdrawn: [],
      promoteAll: false,
    }]);
  });

  it("lê os campos do servidor quando existem", () => {
    const [link] = qualifyLinksOf(tournament({
      qual: {
        mainCategoryId: "main", spots: 4, directSpots: 12,
        promotedCount: 3, withdrawn: ["i1"], promoteAll: true,
      },
    }));
    assert.equal(link.promotedCount, 3);
    assert.deepEqual(link.withdrawn, ["i1"]);
    assert.equal(link.promoteAll, true);
  });

  it("ignora vínculo cuja categoria de qualify não existe", () => {
    assert.deepEqual(
      qualifyLinksOf(tournament({ghost: {mainCategoryId: "main", spots: 4, directSpots: 12}})),
      [],
    );
  });

  it("ignora vínculo cuja principal não existe", () => {
    assert.deepEqual(
      qualifyLinksOf(tournament({qual: {mainCategoryId: "ghost", spots: 4, directSpots: 12}})),
      [],
    );
  });

  it("ignora spots < 1", () => {
    assert.deepEqual(
      qualifyLinksOf(tournament({qual: {mainCategoryId: "main", spots: 0, directSpots: 12}})),
      [],
    );
  });

  it("ignora principal igual ao próprio qualify (mesmo por nome)", () => {
    assert.deepEqual(
      qualifyLinksOf(tournament({
        qual: {mainCategoryId: "Masculino B · Qualify", spots: 4, directSpots: 12},
      })),
      [],
    );
  });

  it("ignora vínculo cuja principal é ela mesma um qualify", () => {
    const cats = [...categories, {id: "main2", categoryName: "Outra"}];
    const links = qualifyLinksOf(tournament({
      qual: {mainCategoryId: "main", spots: 4, directSpots: 12},
      main: {mainCategoryId: "main2", spots: 2, directSpots: 6},
    }, cats));
    // "main" é qualify de "main2"; logo "qual" -> "main" é inválido.
    assert.deepEqual(links.map((l) => l.qualifyCategoryId), ["main"]);
  });
});

describe("qualifyLinksOf · uma principal, um qualify", () => {
  const three = [
    {id: "main", categoryName: "Masculino B"},
    {id: "q_b", categoryName: "Qualify B"},
    {id: "q_a", categoryName: "Qualify A"},
  ];

  it("dois vínculos na mesma principal: fica o de menor chave, em qualquer ordem do mapa", () => {
    const t = tournament({
      q_b: {mainCategoryId: "main", spots: 2},
      q_a: {mainCategoryId: "main", spots: 3},
    }, three);

    assert.deepEqual(qualifyLinksOf(t).map((l) => l.qualifyCategoryId), ["q_a"]);
    assert.equal(qualifyLinkOfMain(t, "main")?.qualifyCategoryId, "q_a");
    assert.equal(isQualifyCategory(t, "q_b"), false);
  });
});

describe("isQualifyCategory", () => {
  const t = tournament({qual: {mainCategoryId: "main", spots: 4, directSpots: 12}});

  it("reconhece pelo id", () => {
    assert.equal(isQualifyCategory(t, "qual"), true);
    assert.equal(isQualifyCategory(t, "main"), false);
  });

  it("reconhece pelo nome (inscrição legada)", () => {
    assert.equal(isQualifyCategory(t, "Masculino B · Qualify"), true);
  });

  it("segue true quando categories[] é regravado sem campos de qualify", () => {
    const rewritten = [
      {id: "main", categoryName: "Masculino B", maxTeams: 16, bracketFormat: "single_elimination"},
      {id: "qual", categoryName: "Masculino B · Qualify", maxTeams: 16,
        bracketFormat: "single_elimination"},
    ];
    const tt = tournament({qual: {mainCategoryId: "main", spots: 4, directSpots: 12}}, rewritten);
    assert.equal(isQualifyCategory(tt, "qual"), true);
  });

  it("é false para torneio sem qualify", () => {
    assert.equal(isQualifyCategory(tournament(), "qual"), false);
  });
});

describe("qualifyLinkOfQualifier / qualifyLinkOfMain", () => {
  const t = tournament({qual: {mainCategoryId: "main", spots: 4, directSpots: 12}});

  it("qualifyLinkOfMain acha pelo id da principal e nulo pelo do qualify", () => {
    assert.equal(qualifyLinkOfMain(t, "main")?.qualifyCategoryId, "qual");
    assert.equal(qualifyLinkOfMain(t, "Masculino B")?.qualifyCategoryId, "qual");
    assert.equal(qualifyLinkOfMain(t, "qual"), null);
  });

  it("qualifyLinkOfQualifier acha pelo qualify e nulo pela principal", () => {
    assert.equal(qualifyLinkOfQualifier(t, "qual")?.mainCategoryId, "main");
    assert.equal(qualifyLinkOfQualifier(t, "main"), null);
  });
});

describe("qualifyLinkRegenerationPatch", () => {
  it("chave do qualify regerada: zera promoteAll e as desistências", () => {
    assert.deepEqual(qualifyLinkRegenerationPatch("qual"), {
      qual: {promoteAll: false, withdrawn: []},
    });
  });
});
