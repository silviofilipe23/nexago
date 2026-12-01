import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {FieldValue} from "firebase-admin/firestore";
import {
  CROSS_REGISTRATION_MAIN_MESSAGE,
  CROSS_REGISTRATION_QUALIFY_MESSAGE,
  QUALIFY_CREATED_VIA,
  crossRegistrationBlock,
  isPromotedRegistration,
  promotedRemovalTournamentPatch,
  qualifyCounterpartCategoryId,
} from "./qualify-registration-rules";

function tournament(): Record<string, unknown> {
  return {
    categories: [
      {id: "q", name: "Qualify", maxTeams: 8},
      {id: "main", name: "Principal", maxTeams: 16},
      {id: "other", name: "Outra", maxTeams: 8},
    ],
    qualify: {q: {mainCategoryId: "main", spots: 4, directSpots: 12, promotedCount: 4}},
  };
}

describe("qualifyCounterpartCategoryId", () => {
  it("devolve a principal para o qualify", () => {
    assert.equal(qualifyCounterpartCategoryId(tournament(), "q"), "main");
  });

  it("devolve o qualify para a principal", () => {
    assert.equal(qualifyCounterpartCategoryId(tournament(), "main"), "q");
  });

  it("aceita a chave legada (nome) da categoria", () => {
    assert.equal(qualifyCounterpartCategoryId(tournament(), "Principal"), "q");
  });

  it("devolve null sem vínculo", () => {
    assert.equal(qualifyCounterpartCategoryId(tournament(), "other"), null);
    assert.equal(qualifyCounterpartCategoryId({categories: tournament().categories}, "main"), null);
  });
});

describe("crossRegistrationBlock", () => {
  const counterpartCategoryKeys = new Set(["main", "Principal"]);

  it("bloqueia quando um atleta já está na categoria contraparte", () => {
    const message = crossRegistrationBlock({
      counterpartCategoryKeys,
      entrantUids: ["u1", "u2"],
      tournamentInscriptions: [{categoryId: "main", participantUids: ["u2", "u9"]}],
    });
    assert.equal(message, "Você já está inscrito na chave principal desta categoria.");
    assert.equal(message, CROSS_REGISTRATION_MAIN_MESSAGE);
  });

  it("casa a inscrição legada que grava o nome da categoria", () => {
    const message = crossRegistrationBlock({
      counterpartCategoryKeys,
      entrantUids: ["u1"],
      tournamentInscriptions: [{categoryId: "Principal", participantUids: ["u1"]}],
    });
    assert.equal(message, CROSS_REGISTRATION_MAIN_MESSAGE);
  });

  it("usa a mensagem espelhada quando a contraparte é o qualify", () => {
    const message = crossRegistrationBlock({
      counterpartCategoryKeys: new Set(["q"]),
      counterpart: "qualify",
      entrantUids: ["u1"],
      tournamentInscriptions: [{categoryId: "q", participantUids: ["u1"]}],
    });
    assert.equal(message, "Você já está inscrito no qualify desta categoria.");
    assert.equal(message, CROSS_REGISTRATION_QUALIFY_MESSAGE);
  });

  it("não bloqueia sem inscrição na contraparte", () => {
    assert.equal(crossRegistrationBlock({
      counterpartCategoryKeys,
      entrantUids: ["u1"],
      tournamentInscriptions: [
        {categoryId: "other", participantUids: ["u1"]},
        {categoryId: "main", participantUids: ["u7"]},
      ],
    }), null);
  });

  it("inscrição promovida do qualify na principal não bloqueia", () => {
    assert.equal(crossRegistrationBlock({
      counterpartCategoryKeys,
      entrantUids: ["u1"],
      tournamentInscriptions: [
        {categoryId: "main", participantUids: ["u1"], createdVia: QUALIFY_CREATED_VIA},
      ],
    }), null);
  });

  it("sem atletas não bloqueia", () => {
    assert.equal(crossRegistrationBlock({
      counterpartCategoryKeys,
      entrantUids: [],
      tournamentInscriptions: [{categoryId: "main", participantUids: ["u1"]}],
    }), null);
  });
});

describe("isPromotedRegistration", () => {
  it("reconhece a inscrição vinda do qualify", () => {
    assert.equal(isPromotedRegistration({createdVia: "qualify"}), true);
    assert.equal(isPromotedRegistration({createdVia: "organizer"}), false);
    assert.equal(isPromotedRegistration({}), false);
  });
});

describe("promotedRemovalTournamentPatch", () => {
  const promoted = {
    categoryId: "main",
    createdVia: "qualify",
    qualifiedFrom: {categoryId: "q", inscriptionId: "i_t1", teamId: "t1"},
  };

  it("devolve a vaga, desconta o promovido e marca a desistência", () => {
    const patch = promotedRemovalTournamentPatch({
      tournament: tournament(),
      registration: promoted,
      occupiedAfterRemoval: 15,
    });
    assert.ok(patch);
    const categories = patch.categories as Array<Record<string, unknown>>;
    assert.equal(categories[1].maxTeams, 15);
    const entry = (patch.qualify as Record<string, Record<string, unknown>>).q;
    assert.ok((entry.promotedCount as FieldValue).isEqual(FieldValue.increment(-1)));
    assert.ok((entry.withdrawn as FieldValue).isEqual(FieldValue.arrayUnion("i_t1")));
  });

  it("nunca desce o teto abaixo de quem está dentro", () => {
    const patch = promotedRemovalTournamentPatch({
      tournament: tournament(),
      registration: promoted,
      occupiedAfterRemoval: 16,
    });
    assert.ok(patch);
    assert.equal("categories" in patch, false);
  });

  it("devolve null para inscrição que não é promovida ou sem vínculo", () => {
    assert.equal(promotedRemovalTournamentPatch({
      tournament: tournament(),
      registration: {...promoted, createdVia: "organizer"},
      occupiedAfterRemoval: 15,
    }), null);
    assert.equal(promotedRemovalTournamentPatch({
      tournament: {categories: tournament().categories},
      registration: promoted,
      occupiedAfterRemoval: 15,
    }), null);
  });
});
