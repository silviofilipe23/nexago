import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {planKobCategoryRepair} from "./king-of-beach-category-guard";

type Data = Record<string, unknown>;

const KOB_CONFIG = {groupCount: 3, groupSize: 4, qualifiers: 4, pointsPerWin: 3};
const KOB_CATEGORY: Data = {
  id: "c1",
  name: "Rei",
  bracketFormat: "king_of_beach",
  teamSize: 1,
  disputeType: "individual",
  genderType: "male",
  kobConfig: KOB_CONFIG,
};
const OTHER_CATEGORY: Data = {id: "c2", name: "Dupla B", bracketFormat: "groups_knockout", teamSize: 2};

const {kobConfig: _dropped, ...withoutConfig} = KOB_CATEGORY;
/** O que o app da loja grava ao salvar o torneio. */
const CLOBBERED: Data = {...withoutConfig, name: "Rei Open", bracketFormat: "groups_knockout"};

const tournament = (categories: unknown, ops?: Data): Data => ({
  name: "Torneio",
  categories,
  ...(ops ? {categoryOps: {c1: ops}} : {}),
});

describe("planKobCategoryRepair: categories[]", () => {
  const before = tournament([KOB_CATEGORY, OTHER_CATEGORY]);

  it("restaura os campos do Rei e mantém o que o organizador editou", () => {
    const plan = planKobCategoryRepair(before, tournament([OTHER_CATEGORY, CLOBBERED]));
    assert.deepEqual(plan, {
      categories: [OTHER_CATEGORY, {...KOB_CATEGORY, name: "Rei Open"}],
      opsPatch: {},
    });
  });

  it("restaura teamSize e disputeType mesmo com o formato intacto", () => {
    const after = tournament([{...KOB_CATEGORY, teamSize: 2, disputeType: "dupla"}, OTHER_CATEGORY]);
    assert.deepEqual(planKobCategoryRepair(before, after)?.categories, [KOB_CATEGORY, OTHER_CATEGORY]);
  });

  it("restaura kobConfig ausente ou inválido", () => {
    const invalid = [undefined, null, {}, {...KOB_CONFIG, groupSize: 3}, {...KOB_CONFIG, qualifiers: 9}];
    for (const kobConfig of invalid) {
      const plan = planKobCategoryRepair(before, tournament([{...KOB_CATEGORY, kobConfig}]));
      assert.deepEqual(plan?.categories, [KOB_CATEGORY]);
    }
  });

  it("categoria excluída: nada a reparar", () => {
    assert.equal(planKobCategoryRepair(before, tournament([OTHER_CATEGORY])), null);
  });

  it("organizador mudou o kobConfig para outro válido: respeita", () => {
    const after = tournament([{...KOB_CATEGORY, kobConfig: {...KOB_CONFIG, groupCount: 4}}]);
    assert.equal(planKobCategoryRepair(before, after), null);
  });

  it("categoria que nunca foi Rei pode mudar de formato", () => {
    const after = tournament([KOB_CATEGORY, {...OTHER_CATEGORY, bracketFormat: "round_robin"}]);
    assert.equal(planKobCategoryRepair(before, after), null);
  });

  it("documento sem categorias não quebra", () => {
    assert.equal(planKobCategoryRepair({}, {}), null);
    assert.equal(planKobCategoryRepair(before, {}), null);
  });

  it("não muta a entrada", () => {
    const after = tournament([CLOBBERED]);
    const copy = structuredClone(after);
    planKobCategoryRepair(before, after);
    assert.deepEqual(after, copy);
  });
});

describe("planKobCategoryRepair: categoryOps", () => {
  const before = tournament([KOB_CATEGORY]);
  const FIELD = "categoryOps.c1.bracketFormatOverride";

  it("chave publicada: o override volta para king_of_beach", () => {
    const after = tournament([KOB_CATEGORY], {
      bracketStatus: "published",
      bracketFormatOverride: "single_elimination",
    });
    assert.deepEqual(planKobCategoryRepair(before, after), {
      categories: null,
      opsPatch: {[FIELD]: "king_of_beach"},
    });
  });

  it("categoria concluída: o override também volta para king_of_beach", () => {
    const after = tournament([KOB_CATEGORY], {
      bracketStatus: "completed",
      bracketFormatOverride: "single_elimination",
    });
    assert.deepEqual(planKobCategoryRepair(before, after)?.opsPatch, {[FIELD]: "king_of_beach"});
  });

  it("chave não publicada: o override é apagado (null)", () => {
    const after = tournament([KOB_CATEGORY], {bracketFormatOverride: "single_elimination"});
    assert.deepEqual(planKobCategoryRepair(before, after), {categories: null, opsPatch: {[FIELD]: null}});
  });

  it("override correto ou ausente: nada a reparar", () => {
    const right = {bracketStatus: "published", bracketFormatOverride: "king_of_beach"};
    assert.equal(planKobCategoryRepair(before, tournament([KOB_CATEGORY], right)), null);
    assert.equal(planKobCategoryRepair(before, tournament([KOB_CATEGORY], {bracketStatus: "published"})), null);
  });
});

describe("planKobCategoryRepair: não entra em laço", () => {
  const before = tournament([KOB_CATEGORY]);

  it("o próprio resultado não pede novo reparo", () => {
    const after = tournament([CLOBBERED], {
      bracketStatus: "published",
      bracketFormatOverride: "single_elimination",
    });
    const plan = planKobCategoryRepair(before, after);
    assert.ok(plan?.categories);
    const repaired = tournament(plan.categories, {
      bracketStatus: "published",
      bracketFormatOverride: plan.opsPatch["categoryOps.c1.bracketFormatOverride"],
    });
    // O gatilho dispara de novo com antes = regravado e depois = reparado.
    assert.equal(planKobCategoryRepair(after, repaired), null);
    assert.equal(planKobCategoryRepair(before, repaired), null);
  });

  it("kobConfig inválido dos dois lados não fica indo e voltando", () => {
    const broken = (groupSize: number) => tournament([{...KOB_CATEGORY, kobConfig: {...KOB_CONFIG, groupSize}}]);
    assert.equal(planKobCategoryRepair(broken(2), broken(3)), null);
  });
});
